import Foundation

/// User preferences, stored in UserDefaults.
@MainActor
final class Settings: ObservableObject {
    static let shared = Settings()

    private let defaults = UserDefaults.standard

    @Published var expandOnHover: Bool {
        didSet { defaults.set(expandOnHover, forKey: "expandOnHover") }
    }

    @Published var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: "hapticsEnabled") }
    }

    @Published var showBluetooth: Bool {
        didSet { defaults.set(showBluetooth, forKey: "showBluetooth") }
    }

    @Published var showCalendar: Bool {
        didSet { defaults.set(showCalendar, forKey: "showCalendar") }
    }

    /// Hides the whole island, for example while watching a video full screen.
    @Published var islandHidden: Bool {
        didSet { defaults.set(islandHidden, forKey: "islandHidden") }
    }

    @Published var autoUpdate: Bool {
        didSet { defaults.set(autoUpdate, forKey: "autoUpdate") }
    }

    private init() {
        defaults.register(defaults: ["expandOnHover": true, "hapticsEnabled": true, "showBluetooth": true, "showCalendar": true, "autoUpdate": true])
        autoUpdate = defaults.bool(forKey: "autoUpdate")
        // Always start visible: a hidden island after a restart looks like the app is gone.
        islandHidden = false
        expandOnHover = defaults.bool(forKey: "expandOnHover")
        hapticsEnabled = defaults.bool(forKey: "hapticsEnabled")
        showBluetooth = defaults.bool(forKey: "showBluetooth")
        showCalendar = defaults.bool(forKey: "showCalendar")
    }
}
