import SwiftUI

/// ISBN / title search form.
struct SearchFormView: View {
    static let titleMaxLength = 100
    private static let inputMinHeight: CGFloat = 48

    var onSearch: (SearchQuery) -> Void
    var onScan: () -> Void

    @Environment(Router.self) private var router
    @FocusState private var isInputFocused: Bool
    /// The input grows with Dynamic Type; the scan button follows its measured height.
    @State private var inputHeight = Self.inputMinHeight

    var body: some View {
        @Bindable var router = router
        ScrollView {
            VStack(spacing: 0) {
                VStack(spacing: Spacing.md) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 72, height: 72)
                        .background(Theme.highlightSoft, in: Circle())
                        .accessibilityHidden(true)
                    Text(L("home.home.leadTextWithTitleSearch"))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 320)
                }
                .padding(.top, Spacing.md)
                .padding(.bottom, Spacing.lg)

                Picker(selection: $router.searchMode) {
                    Text(L("home.home.isbnTab")).tag(SearchMode.isbn)
                    Text(L("home.home.titleTab")).tag(SearchMode.title)
                } label: {
                    EmptyView()
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 260)
                .padding(.bottom, Spacing.md)
                .onChange(of: router.searchMode) { _, mode in
                    Analytics.track("home_change_mode", ["mode": mode.rawValue])
                }

                HStack(spacing: Spacing.sm) {
                    inputField
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { inputHeight = $0 }
                    if router.searchMode == .isbn {
                        Button {
                            Analytics.track("home_click_scan")
                            onScan()
                        } label: {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Color.secondary)
                                .frame(width: inputHeight, height: inputHeight)
                                .background(Color(.secondarySystemFill), in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L("home.home.scanAction"))
                    }
                }

                Button(action: search) {
                    Text(L("home.home.searchAction"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.xxs)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .tint(Theme.accent)
                .disabled(pendingQuery == nil)
                .padding(.top, Spacing.lg)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xl)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(.systemBackground))
    }

    private var inputField: some View {
        @Bindable var router = router
        let isIsbn = router.searchMode == .isbn
        let text = isIsbn ? $router.isbnText : $router.titleText
        return HStack(spacing: Spacing.xs) {
            TextField(isIsbn ? L("home.home.isbnPlaceholder") : L("home.home.titlePlaceholder"), text: text)
                .textInputAutocapitalization(isIsbn ? .characters : .never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($isInputFocused)
                .onSubmit(search)
                .onChange(of: router.isbnText) { Analytics.track("home_type_isbn") }
                .onChange(of: router.titleText) { _, value in
                    Analytics.track("home_type_title")
                    if value.count > Self.titleMaxLength {
                        router.titleText = String(value.prefix(Self.titleMaxLength))
                    }
                }
            if !text.wrappedValue.isEmpty {
                Button {
                    text.wrappedValue = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color(.tertiaryLabel))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("home.home.clearAction"))
            }
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: Self.inputMinHeight)
        .background(Color(.secondarySystemBackground), in: Capsule())
    }

    /// The search to run, or `nil` while the input is not a valid ISBN / title.
    private var pendingQuery: SearchQuery? {
        switch router.searchMode {
        case .isbn:
            let isbn = ISBN.normalize(router.isbnText)
            return ISBN.isValid(isbn) ? .isbn(isbn) : nil
        case .title:
            let title = router.titleText.trimmingCharacters(in: .whitespacesAndNewlines)
            return !title.isEmpty && title.count <= Self.titleMaxLength ? .title(title) : nil
        }
    }

    private func search() {
        guard let query = pendingQuery else { return }
        switch query {
        case .isbn(let isbn): Analytics.track("home_click_search", ["isbnLength": isbn.count])
        case .title(let title): Analytics.track("home_click_search_title", ["titleLength": title.count])
        }
        isInputFocused = false
        onSearch(query)
    }
}

struct HistoryButton: View {
    var action: () -> Void

    var body: some View {
        Button {
            Analytics.track("home_click_history")
            action()
        } label: {
            Label(L("home.home.historyAction"), systemImage: "clock.arrow.circlepath")
        }
        .tint(.primary)
    }
}
