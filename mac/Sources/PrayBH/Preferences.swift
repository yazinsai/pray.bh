import Foundation
import ServiceManagement

/// User settings, persisted in UserDefaults and observable by the UI.
@MainActor
final class Preferences: ObservableObject {
    static let shared = Preferences()

    private let defaults = UserDefaults.standard

    @Published var showPrayerName: Bool { didSet { defaults.set(showPrayerName, forKey: "showPrayerName") } }
    /// Minutes before a prayer when the menu bar switches to a seconds countdown. 0 disables it.
    @Published var countdownMinutes: Int { didSet { defaults.set(countdownMinutes, forKey: "countdownMinutes") } }
    @Published var includeSunrise: Bool { didSet { defaults.set(includeSunrise, forKey: "includeSunrise") } }
    @Published var celebrate: Bool { didSet { defaults.set(celebrate, forKey: "celebrate") } }
    @Published var chime: Bool { didSet { defaults.set(chime, forKey: "chime") } }
    @Published var use24Hour: Bool { didSet { defaults.set(use24Hour, forKey: "use24Hour") } }
    @Published private(set) var launchAtLogin: Bool

    static let countdownChoices = [0, 5, 10, 15, 30]

    private init() {
        defaults.register(defaults: [
            "showPrayerName": true,
            "countdownMinutes": 10,
            "includeSunrise": false,
            "celebrate": true,
            "chime": true,
            "use24Hour": false,
        ])
        showPrayerName = defaults.bool(forKey: "showPrayerName")
        countdownMinutes = defaults.integer(forKey: "countdownMinutes")
        includeSunrise = defaults.bool(forKey: "includeSunrise")
        celebrate = defaults.bool(forKey: "celebrate")
        chime = defaults.bool(forKey: "chime")
        use24Hour = defaults.bool(forKey: "use24Hour")
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("pray.bh: launch at login change failed: \(error.localizedDescription)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    /// A menu bar app is only useful if it is there after a restart, so the
    /// first launch from /Applications opts in once. The toggle stays the user's.
    func registerLoginItemOnFirstLaunch() {
        guard !defaults.bool(forKey: "didOfferLoginItem"),
              Bundle.main.bundlePath.hasPrefix("/Applications/") else { return }
        defaults.set(true, forKey: "didOfferLoginItem")
        setLaunchAtLogin(true)
    }
}
