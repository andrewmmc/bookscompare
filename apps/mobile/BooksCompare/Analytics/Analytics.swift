import Foundation
import PostHog

/// Opt-in product analytics. PostHog is only set up when a project key is configured at build time
/// and the user turned analytics on in Settings.
enum Analytics {
    private static var isSetUp = false
    private static var isEnabled = false

    static func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        guard let key = AppConfiguration.postHogKey else {
            return
        }
        if isSetUp {
            if enabled {
                PostHogSDK.shared.optIn()
            } else {
                PostHogSDK.shared.optOut()
                PostHogSDK.shared.reset()
            }
            return
        }
        guard enabled else {
            return
        }
        let config = PostHogConfig(projectToken: key, host: AppConfiguration.postHogHost ?? PostHogConfig.defaultHost)
        config.captureApplicationLifecycleEvents = true
        config.captureScreenViews = false
        config.preloadFeatureFlags = false
        config.surveys = false
        PostHogSDK.shared.setup(config)
        PostHogSDK.shared.optIn()
        isSetUp = true
    }

    static func track(_ event: String, _ properties: [String: Any] = [:]) {
        guard isSetUp, isEnabled else {
            return
        }
        PostHogSDK.shared.capture(event, properties: properties.isEmpty ? nil : properties)
    }

    static func register(_ properties: [String: Any]) {
        guard isSetUp, isEnabled else {
            return
        }
        PostHogSDK.shared.register(properties)
    }
}
