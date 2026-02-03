import Foundation
import ServiceManagement

/// Manages app settings using UserDefaults
class Settings {
    static let shared = Settings()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let allowDisplaySleep = "allowDisplaySleep"
        static let allowScreenSaver = "allowScreenSaver"
        static let launchAtLogin = "launchAtLogin"
        static let showTimeInMenuBar = "showTimeInMenuBar"
        static let defaultSessionType = "defaultSessionType"
        static let defaultSessionDuration = "defaultSessionDuration"
        static let startSessionOnLaunch = "startSessionOnLaunch"
    }

    private init() {
        registerDefaults()
    }

    private func registerDefaults() {
        defaults.register(defaults: [
            Keys.allowDisplaySleep: false,
            Keys.allowScreenSaver: false,
            Keys.launchAtLogin: false,
            Keys.showTimeInMenuBar: true,
            Keys.defaultSessionType: "indefinite",
            Keys.defaultSessionDuration: 3600,  // 1 hour
            Keys.startSessionOnLaunch: false
        ])
    }

    // MARK: - Properties

    var allowDisplaySleep: Bool {
        get { defaults.bool(forKey: Keys.allowDisplaySleep) }
        set { defaults.set(newValue, forKey: Keys.allowDisplaySleep) }
    }

    var allowScreenSaver: Bool {
        get { defaults.bool(forKey: Keys.allowScreenSaver) }
        set { defaults.set(newValue, forKey: Keys.allowScreenSaver) }
    }

    var launchAtLogin: Bool {
        get { defaults.bool(forKey: Keys.launchAtLogin) }
        set {
            defaults.set(newValue, forKey: Keys.launchAtLogin)
            updateLaunchAtLogin(newValue)
        }
    }

    var showTimeInMenuBar: Bool {
        get { defaults.bool(forKey: Keys.showTimeInMenuBar) }
        set { defaults.set(newValue, forKey: Keys.showTimeInMenuBar) }
    }

    var defaultSessionType: String {
        get { defaults.string(forKey: Keys.defaultSessionType) ?? "indefinite" }
        set { defaults.set(newValue, forKey: Keys.defaultSessionType) }
    }

    var defaultSessionDuration: TimeInterval {
        get { defaults.double(forKey: Keys.defaultSessionDuration) }
        set { defaults.set(newValue, forKey: Keys.defaultSessionDuration) }
    }

    var startSessionOnLaunch: Bool {
        get { defaults.bool(forKey: Keys.startSessionOnLaunch) }
        set { defaults.set(newValue, forKey: Keys.startSessionOnLaunch) }
    }

    // MARK: - Launch at Login

    private func updateLaunchAtLogin(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                print("Failed to update launch at login: \(error)")
            }
        }
    }
}
