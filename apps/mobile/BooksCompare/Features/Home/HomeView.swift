import SwiftUI

/// The search tab. On wide windows (such as an open iPhone Duo) the form and the result sit side by
/// side; opening a store page from the result moves the result left and shows the page on the right.
struct HomeTab: View {
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.homePath) {
            Group {
                if horizontalSizeClass == .regular {
                    SplitHome()
                } else {
                    SearchFormView(onSearch: { router.showResult($0) }, onScan: { router.homePath.append(.scanner) })
                        .navigationTitle(L("navigation.navigation.home"))
                        .navigationBarTitleDisplayMode(.large)
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) {
                                HistoryButton { router.homePath.append(.history) }
                            }
                        }
                }
            }
            .routeDestinations { router.homePath.append($0) }
        }
        .tint(nil)
        .onChange(of: horizontalSizeClass, initial: true) { _, sizeClass in
            router.setHomeSplit(sizeClass == .regular)
        }
    }
}

private struct SplitHome: View {
    @Environment(Router.self) private var router

    var body: some View {
        HStack(spacing: 0) {
            if let page = router.splitPage, let selection = router.splitSelection {
                result(for: selection, leading: AnyView(backButton))
                Divider().ignoresSafeArea()
                VStack(spacing: 0) {
                    PaneHeader(title: page.title) {
                        EmptyView()
                    } trailing: {
                        if page.showsShare { WebShareButton(page: page) }
                    }
                    WebPageContent(url: page.url).id(page.url)
                }
                .transition(.move(edge: .trailing))
            } else {
                VStack(spacing: 0) {
                    PaneHeader(title: L("navigation.navigation.home"), large: true) {
                        EmptyView()
                    } trailing: {
                        HistoryButton { router.homePath.append(.history) }
                    }
                    SearchFormView(onSearch: { router.showResult($0) }, onScan: { router.homePath.append(.scanner) })
                }
                .frame(maxWidth: .infinity)
                Divider().ignoresSafeArea()
                if let selection = router.splitSelection {
                    result(for: selection, leading: nil)
                } else {
                    EmptyStateView(
                        systemImage: "book",
                        title: L("home.home.resultPlaceholderTitle"),
                        description: L("home.home.resultPlaceholderDescription")
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemGroupedBackground))
                }
            }
        }
        .animation(.snappy, value: router.splitPage)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var backButton: some View {
        Button {
            router.splitPage = nil
        } label: {
            Label(L("common.navigation.back"), systemImage: "chevron.backward")
        }
    }

    private func result(for query: SearchQuery, leading: AnyView?) -> some View {
        SearchResultView(query: query, embedded: true, paneLeading: leading) { page in
            router.splitPage = page
        }
        .id(query)
        .frame(maxWidth: .infinity)
    }
}
