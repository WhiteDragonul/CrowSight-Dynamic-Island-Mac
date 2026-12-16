import Foundation
import IOKit.ps

/// Battery level and power source, with iPhone-style events on plug-in and low battery.
@MainActor
final class BatteryMonitor: ObservableObject {
    @Published private(set) var level = 100
    @Published private(set) var isCharging = false
    @Published private(set) var isOnAC = false
    @Published private(set) var hasBattery = false

    var onEvent: ((TransientActivity) -> Void)?

    private var runLoopSource: CFRunLoopSource?
    private var warnedAt: Int?

    init() {
        read(notify: false)
        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOPowerSourceCallbackType = { context in
            guard let context else { return }
            let monitor = Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.read(notify: true) }
        }
        if let source = IOPSNotificationCreateRunLoopSource(callback, context)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
            runLoopSource = source
        }
    }

    private func read(notify: Bool) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return }

        for source in list {
            guard let desc = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  (desc[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }

            let current = desc[kIOPSCurrentCapacityKey] as? Int ?? 0
            let maximum = max(desc[kIOPSMaxCapacityKey] as? Int ?? 100, 1)
            let newLevel = Int((Double(current) / Double(maximum) * 100).rounded())
            let newAC = (desc[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
            let wasAC = isOnAC

            hasBattery = true
            level = newLevel
            isCharging = desc[kIOPSIsChargingKey] as? Bool ?? false
            isOnAC = newAC

            guard notify else { return }
            if newAC && !wasAC {
                warnedAt = nil
                onEvent?(.charging(level: newLevel))
            } else if !newAC && wasAC {
                onEvent?(.unplugged(level: newLevel))
            } else if !newAC, [20, 10, 5].contains(newLevel), warnedAt != newLevel {
                warnedAt = newLevel
                onEvent?(.lowBattery(level: newLevel))
            }
            return
        }
    }
}
