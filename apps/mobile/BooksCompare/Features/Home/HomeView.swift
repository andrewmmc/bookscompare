import SwiftUI

/// The search tab. On wide windows (such as an open iPhone Duo) the form and the result sit side by
/// side, each pane with its own navigation stack; opening a store page from the result moves the
/// result left and shows the page on the right.
struct HomeTab: View {
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        @Bindable var router = router
        Group {
            if horizontalSizeClass == .regular {
                SplitHome()
            } else {
                NavigationStack(path: $router.homePath) {
                    HomeFormScreen()
                        .routeDestinations { router.homePath.append($0) }
                }
            }
        }
        .onChange(of: horizontalSizeClass, initial: true) { _, sizeClass in
            router.setHomeSplit(sizeClass == .regular)
        }
    }
}

private struct HomeFormScreen: View {
    @Environment(Router.self) private var router

    var body: some View {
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

private struct SplitHome: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        HStack(spacing: 0) {
            NavigationStack(path: $router.homePath) {
                Group {
                    if router.splitPage != nil, let selection = router.splitSelection {
                        result(for: selection)
                            .toolbar {
                                ToolbarItem(placement: .topBarLeading) { backButton }
                            }
                    } else {
                        HomeFormScreen()
                    }
                }
                // The tab rail's inset reaches every stack in the tab, though only the trailing pane
                // sits beside the rail.
                .ignoresSafeArea(.container, edges: .trailing)
                .routeDestinations { router.homePath.append($0) }
            }
            .frame(maxWidth: .infinity)
            Divider().ignoresSafeArea()
            NavigationStack {
                if let page = router.splitPage {
                    WebPageScreen(page: page)
                } else if let selection = router.splitSelection {
                    result(for: selection)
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
            .id(router.splitPage)
            .transition(.move(edge: .trailing))
            .frame(maxWidth: .infinity)
        }
        // Split the whole width; the trailing stack still keeps its content clear of the rail.
        .ignoresSafeArea(.container, edges: .trailing)
        .animation(.snappy, value: router.splitPage)
    }

    private var backButton: some View {
        Button {
            router.splitPage = nil
        } label: {
            Label(L("common.navigation.back"), systemImage: "chevron.backward")
        }
    }

    private func result(for query: SearchQuery) -> some View {
        SearchResultView(query: query) { page in
            router.splitPage = page
        }
        .id(query)
    }
}
