import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var confirmingReset = false

    var body: some View {
        let preferences = app.preferences
        List {
            Section(L("settings.settings.generalSection")) {
                NavigationLink(value: Route.languagePreferences) {
                    SettingsRowLabel(systemImage: "character.bubble.fill", color: Theme.accentDeep, title: L("settings.settings.language"), value: languageLabel(preferences.languagePreference))
                }
                NavigationLink(value: Route.openLinksPreferences) {
                    SettingsRowLabel(systemImage: "link", color: Theme.accent, title: L("settings.settings.openLinksIn"), value: openLinksLabel(preferences.openLinksIn))
                }
            }

            Section(L("settings.settings.appearanceSection")) {
                NavigationLink(value: Route.themePreferences) {
                    SettingsRowLabel(systemImage: "circle.lefthalf.filled", color: Theme.accentDeep, title: L("settings.settings.appearance"), value: themeLabel(preferences.themeMode))
                }
            }

            Section(L("settings.settings.contentSection")) {
                NavigationLink(value: Route.bookTypePreferences) {
                    SettingsRowLabel(systemImage: "books.vertical.fill", color: Theme.accent, title: L("settings.settings.bookType"), value: bookTypeLabel(preferences.preferredBookTypes))
                }
                NavigationLink(value: Route.storePreferences) {
                    SettingsRowLabel(
                        systemImage: "storefront.fill",
                        color: Theme.success,
                        title: L("settings.storePreferences.settingsRow"),
                        value: preferences.preferredSources.isEmpty
                            ? L("settings.storePreferences.settingsRowValueAll")
                            : L("settings.storePreferences.settingsRowValue", String(preferences.preferredSources.count))
                    )
                }
            }

            Section(L("settings.settings.syncSection")) {
                Toggle(isOn: binding(\.icloudSyncEnabled, key: "icloudSyncEnabled")) {
                    SettingsRowLabel(systemImage: "icloud.fill", color: Theme.accentDeep, title: L("settings.settings.icloudSync"))
                }
            }

            Section(L("settings.settings.dataSection")) {
                Toggle(isOn: binding(\.analyticsEnabled, key: nil)) {
                    SettingsRowLabel(systemImage: "chart.bar.fill", color: Theme.accentDeep, title: L("settings.settings.analytics"))
                }
                Button(role: .destructive) {
                    Analytics.track("settings_click_reset_all_data")
                    confirmingReset = true
                } label: {
                    HStack(spacing: Spacing.sm) {
                        IconTile(systemImage: "trash.fill", color: Theme.danger)
                        Text(L("settings.settings.resetAllData"))
                            .foregroundStyle(Theme.danger)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .tint(Theme.accent)
        .navigationTitle(L("navigation.navigation.settings"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(L("settings.settings.resetAllDataConfirmTitle"), isPresented: $confirmingReset) {
            Button(L("settings.settings.cancelAction"), role: .cancel) {}
            Button(L("settings.settings.resetAllDataConfirmAction"), role: .destructive) {
                Analytics.track("settings_reset_all_data_confirm")
                app.resetAllData()
            }
        } message: {
            Text(preferences.icloudSyncEnabled
                ? L("settings.settings.resetAllDataConfirmMessageWithIcloud")
                : L("settings.settings.resetAllDataConfirmMessage"))
        }
    }

    private func binding(_ keyPath: WritableKeyPath<Preferences, Bool>, key: String?) -> Binding<Bool> {
        Binding {
            app.preferences[keyPath: keyPath]
        } set: { value in
            if let key {
                Analytics.track("settings_change", ["key": key, "value": String(value)])
            }
            app.updatePreferences { $0[keyPath: keyPath] = value }
        }
    }
}

func languageLabel(_ value: LanguagePreference) -> String {
    switch value {
    case .system: L("settings.settings.languageSystem")
    case .en: L("settings.settings.languageEnglish")
    case .zhTW: L("settings.settings.languageTraditionalChinese")
    }
}

func openLinksLabel(_ value: OpenLinksIn) -> String {
    switch value {
    case .app: L("settings.settings.openLinksInApp")
    case .browser: L("settings.settings.openLinksInBrowser")
    }
}

func themeLabel(_ value: ThemeMode) -> String {
    switch value {
    case .system: L("settings.settings.appearanceSystem")
    case .light: L("settings.settings.appearanceLight")
    case .dark: L("settings.settings.appearanceDark")
    }
}

func bookTypeLabel(_ value: BookTypePreference) -> String {
    switch value {
    case .physical: L("settings.settings.bookTypePhysical")
    case .ebook: L("settings.settings.bookTypeEbook")
    }
}

func bookTypeLabel(_ values: [BookTypePreference]) -> String {
    values.count == 1 ? bookTypeLabel(values[0]) : L("settings.settings.bookTypeAll")
}
