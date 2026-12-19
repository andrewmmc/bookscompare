import SwiftUI

@main
struct BooksCompareApp: App {
    @State private var app = AppModel.live()
    @State private var router = Router()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(router)
                .onOpenURL { router.handle($0) }
                .task {
                    #if DEBUG
                    // `xcrun simctl launch <device> com.andrewmmc.BookPriceApp -openURL 'bookscompare:///?isbn=…'`
                    // opens a deep link without the system's "Open in app?" prompt (for screenshots).
                    if let link = UserDefaults.standard.string(forKey: "openURL").flatMap(URL.init(string:)) {
                        router.handle(link)
                    }
                    #endif
                    await app.runLaunchSync()
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        app.applyLanguage()
                        app.runCloudSync()
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: NSUbiquitousKeyValueStore.didChangeExternallyNotification).receive(on: RunLoop.main)) { _ in
                    app.runCloudSync()
                }
        }
    }
}
