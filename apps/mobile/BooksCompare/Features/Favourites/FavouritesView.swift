import SwiftUI

struct FavouritesTab: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.favouritesPath) {
            FavouritesView()
                .routeDestinations { router.favouritesPath.append($0) }
        }
        .tint(nil)
    }
}

struct FavouritesView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @State private var undoCandidate: Favourite?
    @State private var confirmingUndo = false
    @State private var confirmingClear = false

    private var entries: [Favourite] {
        let direction = app.preferences.favouritesSortDirection
        return app.favourites.stableSorted { direction == .desc ? $0.addedAt > $1.addedAt : $0.addedAt < $1.addedAt }
    }

    var body: some View {
        Group {
            if app.favourites.isEmpty {
                EmptyStateView(
                    systemImage: "heart",
                    title: L("library.favourites.emptyTitle"),
                    description: L("library.favourites.emptyDescription")
                )
            } else {
                List {
                    ForEach(entries) { favourite in
                        Button { open(favourite) } label: { row(favourite) }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(L("library.favourites.removeAction"), role: .destructive) { remove(favourite) }
                                    .accessibilityLabel(L("library.favourites.removeAccessibilityLabel"))
                            }
                    }
                }
                .listStyle(.insetGrouped)
                .foregroundStyle(.primary)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("navigation.navigation.favourites"))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            LibraryToolbar(
                strings: .favourites,
                sortDirection: app.preferences.favouritesSortDirection,
                clearDisabled: app.favourites.isEmpty,
                confirmingClear: $confirmingClear
            ) { direction in
                Analytics.track("favourites_change_sort", ["direction": direction.rawValue])
                app.updatePreferences { $0.favouritesSortDirection = direction }
            } onClearTapped: {
                Analytics.track("favourites_click_clear_all")
            }
        }
        .alert(L("library.favourites.clearAllConfirmTitle"), isPresented: $confirmingClear) {
            Button(L("library.favourites.cancelAction"), role: .cancel) {}
            Button(L("library.favourites.clearAllConfirmAction"), role: .destructive) {
                Analytics.track("favourites_clear_all_confirm")
                app.clearFavourites()
            }
        } message: {
            Text(L("library.favourites.clearAllConfirmMessage"))
        }
        .alert(L("library.favourites.undoRemoveTitle"), isPresented: $confirmingUndo) {
            Button(L("library.favourites.cancelAction"), role: .cancel) {}
            Button(L("common.undoAction"), action: undo)
        }
        .onShake {
            if undoCandidate != nil { confirmingUndo = true }
        }
    }

    private func row(_ favourite: Favourite) -> some View {
        HStack(spacing: Spacing.sm) {
            IconTile(systemImage: "heart.fill", color: Theme.accent)
            LibraryRowText(
                title: favourite.title,
                subtitle: L("library.history.isbnLabel", favourite.isbn),
                meta: L("library.favourites.addedOn", Formatters.dateTime(milliseconds: favourite.addedAt))
            )
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }

    private func open(_ favourite: Favourite) {
        Analytics.track("favourites_open_book")
        router.favouritesPath.append(.searchResult(.isbn(favourite.isbn)))
    }

    private func remove(_ favourite: Favourite) {
        Analytics.track("favourite_remove", ["source": "favourites_swipe"])
        app.removeFavourite(isbn: favourite.isbn)
        undoCandidate = favourite
    }

    private func undo() {
        guard let favourite = undoCandidate else { return }
        undoCandidate = nil
        Analytics.track("favourite_remove_undo", ["method": "shake"])
        app.restoreFavourite(favourite)
    }
}
