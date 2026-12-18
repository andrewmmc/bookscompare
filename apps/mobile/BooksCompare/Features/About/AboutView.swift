import SwiftUI

struct AboutTab: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.aboutPath) {
            AboutView()
                .routeDestinations { router.aboutPath.append($0) }
        }
    }
}

private struct AboutLink: Identifiable {
    var id: String
    var titleKey: String
    var systemImage: String
    var url: String
}

struct AboutView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router

    private let links = [
        AboutLink(id: "privacy", titleKey: "settings.about.items.privacy", systemImage: "checkmark.shield.fill", url: "https://bookscompare.mmc.dev/privacy?embed=1"),
        AboutLink(id: "feedback", titleKey: "settings.about.items.feedback", systemImage: "ellipsis.bubble.fill", url: "https://github.com/andrewmmc/bookscompare/issues"),
        AboutLink(id: "copyright", titleKey: "settings.about.items.copyright", systemImage: "globe", url: "https://andrewmmc.com"),
    ]

    var body: some View {
        List {
            Section {
                VStack(spacing: Spacing.xxs) {
                    Image("Logo")
                        .resizable()
                        .frame(width: 96, height: 96)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .accessibilityHidden(true)
                    Text(L("settings.about.title"))
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .padding(.top, Spacing.sm)
                    Text(L("settings.about.version", AppConfiguration.appVersion, AppConfiguration.buildNumber.isEmpty ? "" : " (\(AppConfiguration.buildNumber))"))
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }

            Section {
                Button {
                    Analytics.track("about_open_settings")
                    router.aboutPath.append(.settings)
                } label: {
                    NavigationRowLabel {
                        SettingsRowLabel(systemImage: "gearshape.fill", color: Theme.accent, title: L("navigation.navigation.settings"))
                    }
                }
            }

            Section {
                ForEach(links) { link in
                    Button { open(link) } label: {
                        NavigationRowLabel {
                            SettingsRowLabel(systemImage: link.systemImage, color: Theme.accent, title: L(link.titleKey))
                        }
                    }
                }
            } footer: {
                Text(L("settings.about.disclaimer"))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, Spacing.md)
            }
        }
        .listStyle(.insetGrouped)
        .foregroundStyle(Color.primary)
        .toolbar(.hidden, for: .navigationBar)
    }

    private func open(_ link: AboutLink) {
        Analytics.track("about_open_link", ["key": link.id])
        if app.preferences.openLinksIn == .app {
            router.aboutPath.append(.webPage(WebPage(title: L(link.titleKey), url: link.url, showsShare: false)))
        } else {
            app.openExternally(link.url)
        }
    }
}

/// A row that pushes a screen: the label and a trailing chevron.
struct NavigationRowLabel<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: Spacing.xs) {
            content
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color(.tertiaryLabel))
        }
        .contentShape(Rectangle())
        .foregroundStyle(Color.primary)
    }
}
