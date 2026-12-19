import SwiftUI
import UIKit

/// Compared offers for an ISBN or title. Pushed on a stack, or shown in a pane of the two-pane home.
struct SearchResultView: View {
    var query: SearchQuery
    var openPage: (WebPage) -> Void

    @Environment(AppModel.self) private var app
    @State private var model: SearchResultModel
    @State private var sortMode: ResultSortMode = .price

    init(query: SearchQuery, openPage: @escaping (WebPage) -> Void) {
        self.query = query
        self.openPage = openPage
        _model = State(initialValue: SearchResultModel(query: query))
    }

    var body: some View {
        content
            .background(Color(.systemGroupedBackground))
            .navigationTitle(L("navigation.navigation.searchResult"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    SearchResultActions(query: query, data: model.data, sortMode: $sortMode)
                }
            }
            .task(id: app.language) {
                await model.load(app: app)
            }
            .onChange(of: sortMode) { _, mode in
                Analytics.track("search_result_change_sort", ["sortMode": mode.rawValue])
            }
    }

    @ViewBuilder
    private var content: some View {
        let groups = model.offerGroups(preferences: app.preferences, sortMode: sortMode)
        // When a refresh fails, earlier results stay on screen with a note above them.
        if model.error != nil, model.data == nil || groups.isEmpty {
            EmptyStateView(
                systemImage: "icloud.slash",
                title: L("search.searchResult.networkErrorTitle"),
                description: L("search.searchResult.networkErrorDescription"),
                actionLabel: L("search.searchResult.retryAction"),
                actionSystemImage: "arrow.clockwise",
                isActionInProgress: model.isRefreshing,
                action: retry,
                onRefresh: refresh
            )
        } else if let data = model.data, groups.isEmpty {
            emptyState(for: data)
        } else {
            List {
                if model.error != nil {
                    Section {
                        Label(L("search.searchResult.refreshFailedMessage"), systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                        Button(L("search.searchResult.retryAction"), systemImage: "arrow.clockwise", action: retry)
                            .disabled(model.isRefreshing)
                    }
                }
                ForEach(groups, id: \.id) { group in
                    // The lowest price is compared within one book, not across a title search.
                    let lowestPrice = group.offers.count > 1 ? group.offers.map(\.price).min() : nil
                    Section {
                        ForEach(group.offers, id: \.listID) { offer in
                            OfferRow(
                                offer: offer,
                                showsLowestBadge: offer.price == lowestPrice,
                                showsFavourite: queryIsTitle && offer.isbn != nil
                            ) { open(offer) }
                        }
                    } header: {
                        if let title = group.title {
                            Text(title)
                                .textCase(nil)
                                .lineLimit(2)
                        } else {
                            Text(LPlural("search.searchResult.resultsCount", count: group.offers.count))
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .refreshable { await refresh() }
            .overlay {
                if model.isLoading, model.data == nil {
                    LoadingOverlay(label: L("search.searchResult.loadingLabel"))
                }
            }
        }
    }

    @ViewBuilder
    private func emptyState(for data: SearchResultData) -> some View {
        if !data.offers.isEmpty {
            EmptyStateView(
                systemImage: "line.3.horizontal.decrease.circle",
                title: L("search.searchResult.filteredEmptyTitle"),
                description: L("search.searchResult.filteredEmptyDescription"),
                onRefresh: refresh
            )
        } else if SearchResultLogic.allSourcesErrored(data.sources) {
            EmptyStateView(
                systemImage: "icloud.slash",
                title: L("search.searchResult.allErroredTitle"),
                description: L("search.searchResult.allErroredDescription"),
                actionLabel: L("search.searchResult.retryAction"),
                actionSystemImage: "arrow.clockwise",
                isActionInProgress: model.isRefreshing,
                action: retry,
                onRefresh: refresh
            )
        } else if !data.liveScraping {
            EmptyStateView(
                systemImage: "wrench.and.screwdriver",
                title: L("search.searchResult.notLiveTitle"),
                description: L("search.searchResult.notLiveDescription"),
                actionLabel: L("search.searchResult.retryAction"),
                actionSystemImage: "arrow.clockwise",
                isActionInProgress: model.isRefreshing,
                action: retry,
                onRefresh: refresh
            )
        } else {
            EmptyStateView(
                systemImage: "magnifyingglass",
                title: L("search.searchResult.notFoundTitle"),
                description: queryIsTitle
                    ? L("search.searchResult.notFoundTitleDescription")
                    : L("search.searchResult.notFoundIsbnDescription"),
                actionLabel: L("search.searchResult.retryAction"),
                actionSystemImage: "arrow.clockwise",
                isActionInProgress: model.isRefreshing,
                action: retry,
                onRefresh: refresh
            )
        }
    }

    private var queryIsTitle: Bool {
        if case .title = query { return true }
        return false
    }

    private func retry() {
        Task { await refresh() }
    }

    private func refresh() async {
        await model.refresh(app: app)
    }

    private func open(_ offer: BookOffer) {
        Analytics.track("search_result_open_offer", ["sourceId": offer.sourceId.rawValue])
        if app.preferences.openLinksIn == .browser {
            app.openExternally(offer.url)
        } else {
            openPage(WebPage(title: "\(offer.sourceName) - \(offer.title)", url: offer.url, showsShare: true))
        }
    }
}

private extension BookOffer {
    var listID: String { "\(sourceId.rawValue):\(sourceProductId):\(url)" }
}

/// Copy, sort and (for an ISBN lookup) favourite actions.
struct SearchResultActions: View {
    var query: SearchQuery
    var data: SearchResultData?
    @Binding var sortMode: ResultSortMode
    @Environment(AppModel.self) private var app
    @State private var copied = false

    var body: some View {
        Button {
            UIPasteboard.general.string = query.value
            Analytics.track("search_result_copy_query", ["searchType": query.searchType])
            copied = true
        } label: {
            Label(copyLabel, systemImage: copied ? "checkmark" : "doc.on.doc")
                .contentTransition(.symbolEffect(.replace))
        }
        .tint(copied ? Theme.accent : .primary)
        .sensoryFeedback(.success, trigger: copied) { _, new in new }
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .milliseconds(1600))
            copied = false
        }

        Menu {
            Picker(L("search.searchResult.sortByLabel"), selection: $sortMode) {
                ForEach(ResultSortMode.allCases, id: \.self) { mode in
                    Text(L("search.searchResult.sortOptions.\(mode.rawValue)")).tag(mode)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Label(L("search.searchResult.sortAccessibilityLabel"), systemImage: "arrow.up.arrow.down")
        }
        .tint(sortMode == .price ? .primary : Theme.accent)

        if case .isbn(let isbn) = query, let title = data?.bookTitle, !title.isEmpty {
            let isFavourite = app.isFavourite(isbn)
            Button {
                if isFavourite {
                    Analytics.track("favourite_remove", ["source": "search_result_header"])
                    app.removeFavourite(isbn: isbn)
                } else {
                    Analytics.track("favourite_add", ["source": "search_result_header"])
                    app.addFavourite(isbn: isbn, title: title)
                }
            } label: {
                Label(
                    isFavourite ? L("library.favourites.removeAccessibilityLabel") : L("library.favourites.addAccessibilityLabel"),
                    systemImage: isFavourite ? "heart.fill" : "heart"
                )
                .contentTransition(.symbolEffect(.replace))
            }
            .tint(isFavourite ? Theme.accent : .primary)
            .sensoryFeedback(.impact(weight: .light), trigger: isFavourite)
        }
    }

    private var copyLabel: String {
        if copied { return L("search.searchResult.copiedAccessibilityLabel") }
        if case .title = query { return L("search.searchResult.copyTitleAccessibilityLabel") }
        return L("search.searchResult.copyIsbnAccessibilityLabel")
    }
}

private struct OfferRow: View {
    var offer: BookOffer
    var showsLowestBadge: Bool
    var showsFavourite: Bool
    var action: () -> Void
    @Environment(AppModel.self) private var app

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: Spacing.sm) {
                AsyncImage(url: URL(string: offer.imageUrl)) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color(.secondarySystemGroupedBackground)
                }
                .frame(width: 64, height: 80)
                .background(Color(.systemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    if showsLowestBadge || offer.isEbook {
                        HStack(spacing: Spacing.xxs) {
                            if showsLowestBadge {
                                Label(L("search.searchResult.lowestPriceBadge"), systemImage: "tag.fill")
                                    .labelStyle(BadgeLabelStyle())
                                    .foregroundStyle(Color(.systemBackground))
                                    .background(Theme.accent, in: Capsule())
                            }
                            if offer.isEbook {
                                Text(L("search.searchResult.ebookBadge"))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Color.secondary)
                                    .padding(.horizontal, Spacing.xs)
                                    .padding(.vertical, 2)
                                    .background(Theme.highlightSoft, in: Capsule())
                            }
                        }
                    }
                    Text("\(offer.sourceName): \(offer.title)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if !offer.authors.isEmpty {
                        Text(offer.authors.joined(separator: L("common.list.separator")))
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                            .lineLimit(1)
                    }
                    if !offer.publisher.isEmpty {
                        Text(offer.publisher)
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .trailing) {
                    if showsFavourite, let isbn = offer.isbn {
                        favouriteButton(isbn: isbn)
                    }
                    Spacer(minLength: 0)
                    PriceTag(currency: offer.currency, price: offer.price, discountRate: offer.discountRate)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("offer-\(offer.sourceProductId)")
    }

    private func favouriteButton(isbn: String) -> some View {
        let isFavourite = app.isFavourite(isbn)
        return Button {
            if isFavourite {
                Analytics.track("favourite_remove", ["source": "search_result_row"])
                app.removeFavourite(isbn: isbn)
            } else {
                Analytics.track("favourite_add", ["source": "search_result_row"])
                app.addFavourite(isbn: isbn, title: offer.title)
            }
        } label: {
            Image(systemName: isFavourite ? "heart.fill" : "heart")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isFavourite ? Theme.accent : .secondary)
                .frame(width: 32, height: 32)
                .background(Color(.tertiarySystemFill), in: Circle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(isFavourite ? L("library.favourites.removeAccessibilityLabel") : L("library.favourites.addAccessibilityLabel"))
        .sensoryFeedback(.impact(weight: .light), trigger: isFavourite)
    }
}

private struct BadgeLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 2) {
            configuration.icon.font(.system(size: 9, weight: .bold))
            configuration.title.font(.caption2.weight(.bold))
        }
        .padding(.horizontal, Spacing.xs)
        .padding(.vertical, 2)
    }
}
