import SwiftUI

/// Single choice, marked with a checkmark.
struct SelectionPreferenceView<Value: Hashable>: View {
    var title: String
    var description: String
    var options: [(value: Value, label: String)]
    var selection: Value
    var onSelect: (Value) -> Void

    var body: some View {
        List {
            Section {
                ForEach(options, id: \.value) { option in
                    Button {
                        if option.value != selection { onSelect(option.value) }
                    } label: {
                        HStack {
                            Text(option.label).foregroundStyle(.primary)
                            Spacer()
                            if option.value == selection {
                                Image(systemName: "checkmark")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(option.value == selection ? .isSelected : [])
                }
            } header: {
                Text(description).textCase(nil)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Multiple choice, each with a switch.
struct TogglePreferenceView<Value: Hashable>: View {
    var title: String
    var description: String
    var options: [(value: Value, label: String)]
    var selected: [Value]
    var onChange: ([Value]) -> Void

    var body: some View {
        List {
            Section {
                ForEach(options, id: \.value) { option in
                    Toggle(option.label, isOn: Binding {
                        selected.contains(option.value)
                    } set: { isOn in
                        onChange(isOn ? selected + [option.value] : selected.filter { $0 != option.value })
                    })
                }
            } header: {
                Text(description).textCase(nil)
            }
        }
        .listStyle(.insetGrouped)
        .tint(Theme.accent)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct LanguagePreferencesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        SelectionPreferenceView(
            title: L("settings.settings.language"),
            description: L("settings.settings.languageDescription"),
            options: LanguagePreference.allCases.map { ($0, languageLabel($0)) },
            selection: app.preferences.languagePreference
        ) { value in
            Analytics.track("settings_change", ["key": "languagePreference", "value": value.rawValue])
            app.updatePreferences { $0.languagePreference = value }
        }
    }
}

struct OpenLinksPreferencesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        SelectionPreferenceView(
            title: L("settings.settings.openLinksIn"),
            description: L("settings.settings.openLinksDescription"),
            options: OpenLinksIn.allCases.map { ($0, openLinksLabel($0)) },
            selection: app.preferences.openLinksIn
        ) { value in
            Analytics.track("settings_change", ["key": "openLinksIn", "value": value.rawValue])
            app.updatePreferences { $0.openLinksIn = value }
        }
    }
}

struct ThemePreferencesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        SelectionPreferenceView(
            title: L("settings.settings.appearance"),
            description: L("settings.settings.appearanceDescription"),
            options: ThemeMode.allCases.map { ($0, themeLabel($0)) },
            selection: app.preferences.themeMode
        ) { value in
            Analytics.track("settings_change", ["key": "themeMode", "value": value.rawValue])
            app.updatePreferences { $0.themeMode = value }
        }
    }
}

struct StorePreferencesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        TogglePreferenceView(
            title: L("settings.storePreferences.title"),
            description: L("settings.storePreferences.description"),
            options: BookSourceID.allCases.map { ($0, $0.displayName) },
            selected: app.preferences.preferredSources
        ) { next in
            Analytics.track("settings_change", ["key": "preferredSources", "value": next.map(\.rawValue).joined(separator: ",")])
            app.updatePreferences { $0.preferredSources = next }
        }
    }
}

struct BookTypePreferencesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        TogglePreferenceView(
            title: L("settings.settings.bookType"),
            description: L("settings.settings.bookTypeDescription"),
            options: BookTypePreference.allCases.map { ($0, bookTypeLabel($0)) },
            selected: app.preferences.preferredBookTypes
        ) { next in
            Analytics.track("settings_change", ["key": "preferredBookTypes", "value": next.map(\.rawValue).joined(separator: ",")])
            app.updatePreferences { $0.preferredBookTypes = next }
        }
    }
}
