import SwiftUI

struct HistoryView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @State private var undoCandidate: HistoryEntry?
    @State private var confirmingUndo = false
    @State private var confirmingClear = false

    private var entries: [HistoryEntry] {
        let direction = app.preferences.historySortDirection
        return app.history.stableSorted { direction == .desc ? $0.viewedAt > $1.viewedAt : $0.viewedAt < $1.viewedAt }
    }

    var body: some View {
        Group {
            if app.history.isEmpty {
                EmptyStateView(
                    systemImage: "clock",
                    title: L("library.history.emptyTitle"),
                    description: L("library.history.emptyDescription")
                )
            } else {
                List {
                    ForEach(entries) { entry in
                        Button { open(entry) } label: { HistoryRow(entry: entry) }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(L("library.history.deleteAction"), role: .destructive) { remove(entry) }
                                    .accessibilityLabel(L("library.history.deleteAccessibilityLabel"))
                            }
                    }
                }
                .listStyle(.insetGrouped)
                .foregroundStyle(Color.primary)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(L("navigation.navigation.history"))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            LibraryToolbar(
                strings: .history,
                sortDirection: app.preferences.historySortDirection,
                clearDisabled: app.history.isEmpty,
                confirmingClear: $confirmingClear
            ) { direction in
                Analytics.track("history_change_sort", ["direction": direction.rawValue])
                app.updatePreferences { $0.historySortDirection = direction }
            } onClearTapped: {
                Analytics.track("history_click_clear_all")
            }
        }
        .alert(L("library.history.clearAllConfirmTitle"), isPresented: $confirmingClear) {
            Button(L("library.history.cancelAction"), role: .cancel) {}
            Button(L("library.history.clearAllConfirmAction"), role: .destructive) {
                Analytics.track("history_clear_all_confirm")
                app.clearHistory()
            }
        } message: {
            Text(L("library.history.clearAllConfirmMessage"))
        }
        .alert(L("library.history.undoDeleteTitle"), isPresented: $confirmingUndo) {
            Button(L("library.history.cancelAction"), role: .cancel) {}
            Button(L("common.undoAction"), action: undo)
        }
        .onShake {
            if undoCandidate != nil { confirmingUndo = true }
        }
    }

    private func open(_ entry: HistoryEntry) {
        Analytics.track("history_open_entry", ["type": entry.typeName])
        router.showResult(entry.query)
    }

    private func remove(_ entry: HistoryEntry) {
        Analytics.track("history_remove_entry", ["type": entry.typeName, "source": "history_swipe"])
        app.removeHistory(entry)
        undoCandidate = entry
    }

    private func undo() {
        guard let entry = undoCandidate else { return }
        undoCandidate = nil
        Analytics.track("history_remove_undo", ["type": entry.typeName, "method": "shake"])
        app.restoreHistory(entry)
    }
}

private struct HistoryRow: View {
    var entry: HistoryEntry

    var body: some View {
        HStack(spacing: Spacing.sm) {
            switch entry {
            case .isbn(let isbn, let title, _):
                IconTile(systemImage: "barcode", color: Theme.accent)
                LibraryRowText(
                    title: title ?? L("library.history.isbnLabel", isbn),
                    subtitle: title == nil ? nil : L("library.history.isbnLabel", isbn),
                    meta: L("library.history.viewedOn", Formatters.dateTime(milliseconds: entry.viewedAt))
                )
            case .title(let title, _):
                IconTile(systemImage: "magnifyingglass", color: Theme.accentDeep)
                LibraryRowText(
                    title: title,
                    subtitle: nil,
                    meta: L("library.history.viewedOn", Formatters.dateTime(milliseconds: entry.viewedAt))
                )
            }
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color(.tertiaryLabel))
        }
        .contentShape(Rectangle())
    }
}
