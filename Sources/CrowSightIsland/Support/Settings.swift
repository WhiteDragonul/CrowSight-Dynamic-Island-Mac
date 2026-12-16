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

    private init() {
        defaults.register(defaults: ["expandOnHover": true, "hapticsEnabled": true, "showBluetooth": true, "showCalendar": true])
        expandOnHover = defaults.bool(forKey: "expandOnHover")
        hapticsEnabled = defaults.bool(forKey: "hapticsEnabled")
        showBluetooth = defaults.bool(forKey: "showBluetooth")
        showCalendar = defaults.bool(forKey: "showCalendar")
    }
}
