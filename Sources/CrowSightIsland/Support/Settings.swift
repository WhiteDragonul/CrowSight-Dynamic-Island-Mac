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

    private init() {
        defaults.register(defaults: ["expandOnHover": true, "hapticsEnabled": true])
        expandOnHover = defaults.bool(forKey: "expandOnHover")
        hapticsEnabled = defaults.bool(forKey: "hapticsEnabled")
    }
}
