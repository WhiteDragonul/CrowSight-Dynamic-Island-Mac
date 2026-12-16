import AppKit

@MainActor
enum Haptics {
    /// A light tap on the Force Touch trackpad, like the iPhone island's open feedback.
    static func tap() {
        guard Settings.shared.hapticsEnabled else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }
}
