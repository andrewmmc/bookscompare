import SwiftUI

/// Title, optional ISBN line and date, shared by History and Favourites rows.
struct LibraryRowText: View {
    var title: String
    var subtitle: String?
    var meta: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            if let subtitle {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
            Text(meta)
                .font(.caption)
                .foregroundStyle(Color.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct LibraryStrings {
    var namespace: String

    static let history = LibraryStrings(namespace: "library.history")
    static let favourites = LibraryStrings(namespace: "library.favourites")

    func callAsFunction(_ key: String) -> String {
        L("\(namespace).\(key)")
    }
}

/// Sort and "Clear all" actions for History and Favourites.
struct LibraryToolbar: ToolbarContent {
    var strings: LibraryStrings
    var sortDirection: SortDirection
    var clearDisabled: Bool
    @Binding var confirmingClear: Bool
    var onSortChange: @MainActor (SortDirection) -> Void
    var onClearTapped: () -> Void

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Menu {
                Picker(strings("sortAction"), selection: Binding(get: { sortDirection }, set: { onSortChange($0) })) {
                    Text(strings("newestFirstAction")).tag(SortDirection.desc)
                    Text(strings("oldestFirstAction")).tag(SortDirection.asc)
                }
                .pickerStyle(.inline)
            } label: {
                Label(strings("sortAction"), systemImage: "arrow.up.arrow.down")
            }
            .tint(.primary)
            Button {
                onClearTapped()
                confirmingClear = true
            } label: {
                Label(strings("clearAllAction"), systemImage: "trash")
            }
            .disabled(clearDisabled)
            .tint(.primary)
        }
    }
}
