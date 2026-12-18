import SwiftUI
import WebKit

/// An in-app page with the bookstore or About link. Same-origin navigation stays in the page,
/// embedded frames load in place, and links to other sites open outside the app.
struct WebPageScreen: View {
    var page: WebPage

    var body: some View {
        WebPageContent(url: page.url)
            .id(page.url)
            .navigationTitle(page.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if page.showsShare {
                    ToolbarItem(placement: .topBarTrailing) {
                        WebShareButton(page: page)
                    }
                }
            }
    }
}

struct WebShareButton: View {
    var page: WebPage

    var body: some View {
        if let url = URL(string: page.url) {
            ShareLink(item: url, subject: Text(page.title)) {
                Label(L("common.webview.shareAccessibility"), systemImage: "square.and.arrow.up")
            }
            .simultaneousGesture(TapGesture().onEnded { Analytics.track("webview_share") })
            .tint(.primary)
        }
    }
}

enum WebLoadState: Equatable {
    case loading
    case ready
    case notFound
    case error
}

struct WebPageContent: View {
    var url: String
    @Environment(AppModel.self) private var app
    @Environment(\.colorScheme) private var colorScheme
    @State private var loadState: WebLoadState = .loading
    @State private var reloadCount = 0

    var body: some View {
        switch loadState {
        case .notFound:
            EmptyStateView(
                systemImage: "doc.text",
                title: L("common.webview.notFoundTitle"),
                description: L("common.webview.notFoundDescription"),
                actionLabel: L("common.webview.notFoundAction"),
                actionSystemImage: "safari",
                action: { app.openExternally(url) }
            )
        case .error:
            EmptyStateView(
                systemImage: "icloud.slash",
                title: L("common.webview.errorTitle"),
                description: L("common.webview.errorDescription"),
                actionLabel: L("common.retryAction"),
                actionSystemImage: "arrow.clockwise",
                action: reload,
                secondaryActionLabel: L("common.webview.errorAction"),
                secondaryAction: { app.openExternally(url) },
                onRefresh: { reload() }
            )
        case .loading, .ready:
            WebView(url: url, colorScheme: colorScheme, loadState: $loadState) { app.openExternally($0) }
                .id(reloadCount)
                .overlay {
                    if loadState == .loading {
                        LoadingOverlay(label: L("common.webview.loadingLabel"))
                    }
                }
                .onAppear {
                    if WebNavigationPolicy.secureOrigin(of: url) == nil {
                        loadState = .error
                    }
                }
        }
    }
}

extension WebPageContent {
    fileprivate func reload() {
        reloadCount += 1
        loadState = WebNavigationPolicy.secureOrigin(of: url) == nil ? .error : .loading
    }
}

nonisolated enum WebNavigationPolicy {
    enum Decision: Equatable {
        case allow
        case openExternally
        case cancel
    }

    /// `scheme://host[:port]` for https URLs, else `nil`.
    static func secureOrigin(of urlString: String) -> String? {
        guard let components = URLComponents(string: urlString), components.scheme?.lowercased() == "https",
              let host = components.host?.lowercased(), !host.isEmpty
        else {
            return nil
        }
        return "https://\(host)" + (components.port.map { ":\($0)" } ?? "")
    }

    static func decide(requestURL: String, initialOrigin: String?, isMainFrame: Bool) -> Decision {
        if requestURL == "about:blank" {
            return .allow
        }
        let origin = secureOrigin(of: requestURL)
        if origin != nil, origin == initialOrigin {
            return .allow
        }
        // Embedded frames (such as a store's YouTube trailer) load in the page; opening them
        // externally would leave the app as soon as the page loads.
        if !isMainFrame {
            return origin == nil ? .cancel : .allow
        }
        return origin == nil ? .cancel : .openExternally
    }
}

private struct WebView: UIViewRepresentable {
    var url: String
    var colorScheme: ColorScheme
    @Binding var loadState: WebLoadState
    var openExternally: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.userContentController.addUserScript(
            WKUserScript(source: Self.colorSchemeScript(colorScheme), injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )
        configuration.userContentController.addUserScript(
            WKUserScript(source: Self.colorSchemeScript(colorScheme), injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        )
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        context.coordinator.initialOrigin = WebNavigationPolicy.secureOrigin(of: url)
        if let target = URL(string: url), context.coordinator.initialOrigin != nil {
            webView.load(URLRequest(url: target))
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.appliedScheme != colorScheme {
            context.coordinator.appliedScheme = colorScheme
            webView.evaluateJavaScript(Self.colorSchemeScript(colorScheme))
        }
    }

    static func colorSchemeScript(_ colorScheme: ColorScheme) -> String {
        let scheme = colorScheme == .dark ? "dark" : "light"
        let background = colorScheme == .dark ? "#000000" : "#ffffff"
        return """
        (function () {
          document.documentElement.style.colorScheme = '\(scheme)';
          var style = document.getElementById('bookscompare-color-scheme');
          if (!style) {
            style = document.createElement('style');
            style.id = 'bookscompare-color-scheme';
            (document.head || document.documentElement).appendChild(style);
          }
          style.textContent = ':root { color-scheme: \(scheme); } body { background-color: \(background); }';
        })();
        true;
        """
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: WebView
        var initialOrigin: String?
        var appliedScheme: ColorScheme?

        init(parent: WebView) {
            self.parent = parent
            appliedScheme = parent.colorScheme
        }

        private func setState(_ state: WebLoadState) {
            if parent.loadState != state {
                parent.loadState = state
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
        ) {
            let requestURL = navigationAction.request.url?.absoluteString ?? ""
            // A missing target frame is a new window (`target="_blank"`), treated as top-level.
            let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
            switch WebNavigationPolicy.decide(requestURL: requestURL, initialOrigin: initialOrigin, isMainFrame: isMainFrame) {
            case .allow:
                decisionHandler(.allow)
            case .openExternally:
                decisionHandler(.cancel)
                parent.openExternally(requestURL)
            case .cancel:
                decisionHandler(.cancel)
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse,
            decisionHandler: @escaping @MainActor (WKNavigationResponsePolicy) -> Void
        ) {
            if navigationResponse.isForMainFrame, let response = navigationResponse.response as? HTTPURLResponse, response.statusCode >= 400 {
                setState(response.statusCode == 404 ? .notFound : .error)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if parent.loadState == .loading {
                setState(.ready)
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            handle(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
            handle(error)
        }

        private func handle(_ error: any Error) {
            let nsError = error as NSError
            // Cancelled loads and policy interruptions are our own decisions, not failures.
            let ignored = (nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled)
                || (nsError.domain == "WebKitErrorDomain" && nsError.code == 102)
            if !ignored {
                setState(.error)
            }
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if let requestURL = navigationAction.request.url?.absoluteString {
                switch WebNavigationPolicy.decide(requestURL: requestURL, initialOrigin: initialOrigin, isMainFrame: true) {
                case .allow: webView.load(navigationAction.request)
                case .openExternally: parent.openExternally(requestURL)
                case .cancel: break
                }
            }
            return nil
        }
    }
}
