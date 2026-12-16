import Foundation
import IOBluetooth

/// Shows a live activity when Bluetooth devices like AirPods connect or disconnect.
@MainActor
final class BluetoothMonitor: NSObject {
    /// Name, SF Symbol and whether the device connected (true) or disconnected (false).
    var onEvent: ((String, String, Bool) -> Void)?

    private var connectNotification: IOBluetoothUserNotification?
    private var disconnectNotifications: [IOBluetoothUserNotification] = []
    private let launchedAt = Date()

    override init() {
        super.init()
        connectNotification = IOBluetoothDevice.register(
            forConnectNotifications: self,
            selector: #selector(deviceConnected(_:device:))
        )
    }

    @objc private func deviceConnected(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        if let note = device.register(forDisconnectNotification: self, selector: #selector(deviceDisconnected(_:device:))) {
            disconnectNotifications.append(note)
        }
        // Devices already connected at launch are reported right away; don't announce those.
        guard Date().timeIntervalSince(launchedAt) > 4 else { return }
        onEvent?(device.name ?? "Device", Self.symbol(for: device), true)
    }

    @objc private func deviceDisconnected(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        notification.unregister()
        disconnectNotifications.removeAll { $0 === notification }
        onEvent?(device.name ?? "Device", Self.symbol(for: device), false)
    }

    static func symbol(for device: IOBluetoothDevice) -> String {
        let name = (device.name ?? "").lowercased()
        if name.contains("airpods max") { return "airpodsmax" }
        if name.contains("airpods pro") { return "airpodspro" }
        if name.contains("airpods") { return "airpods" }
        if name.contains("beats") { return "beats.headphones" }
        if name.contains("keyboard") { return "keyboard" }
        if name.contains("trackpad") { return "rectangle.and.hand.point.up.left" }
        if name.contains("mouse") { return "magicmouse" }
        if name.contains("controller") || name.contains("dualsense") || name.contains("xbox") { return "gamecontroller.fill" }
        switch device.deviceClassMajor {
        case BluetoothDeviceClassMajor(kBluetoothDeviceClassMajorAudio): return "headphones"
        case BluetoothDeviceClassMajor(kBluetoothDeviceClassMajorPhone): return "iphone"
        case BluetoothDeviceClassMajor(kBluetoothDeviceClassMajorPeripheral): return "keyboard"
        default: return "dot.radiowaves.left.and.right"
        }
    }
}
