import AppKit
import Carbon.HIToolbox
import Combine
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var islandController: IslandWindowController?
    private var model: IslandModel?
    private var statusItem: NSStatusItem?
    private let settings = Settings.shared
    private var hiddenObserver: AnyCancellable?
    private var hotKey: EventHotKeyRef?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let model = IslandModel()
        self.model = model
        islandController = IslandWindowController(model: model)
        Updater.shared.startAutomaticChecks()
        islandController?.show()
        enableOpenAtLoginOnFirstLaunch()
        setupStatusItem()
        registerHideHotKey()
        hiddenObserver = settings.$islandHidden.dropFirst().sink { [weak self] _ in
            DispatchQueue.main.async { self?.rebuildMenu() }
        }
    }

    /// ⌃⌥H shows or hides the island from anywhere, including full-screen video.
    /// A Carbon hot key needs no Accessibility permission.
    private func registerHideHotKey() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { Settings.shared.islandHidden.toggle() }
            }
            return noErr
        }, 1, &spec, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x4353_4949), id: 1)
        RegisterEventHotKey(UInt32(kVK_ANSI_H), UInt32(controlKey | optionKey), id, GetApplicationEventTarget(), 0, &hotKey)
    }

    /// Turns on Open at Login the first time the app runs, so the island is back after a restart
    /// or shutdown. The user can still turn it off from the menu bar item.
    private func enableOpenAtLoginOnFirstLaunch() {
        let key = "didSetUpOpenAtLogin"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        do {
            if SMAppService.mainApp.status != .enabled {
                try SMAppService.mainApp.register()
            }
            UserDefaults.standard.set(true, forKey: key)
        } catch {
            NSLog("CrowSight Island: could not enable Open at Login: \(error.localizedDescription)")
        }
    }

    // MARK: - Menu bar item

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "capsule.fill", accessibilityDescription: "CrowSight Island")
        item.button?.image?.isTemplate = true
        statusItem = item
        rebuildMenu()
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        statusItem?.button?.image = NSImage(
            systemSymbolName: settings.islandHidden ? "eye.slash" : "capsule.fill",
            accessibilityDescription: "CrowSight Island"
        )
        statusItem?.button?.image?.isTemplate = true

        let visibility = NSMenuItem(
            title: settings.islandHidden ? "Show Island" : "Hide Island",
            action: #selector(toggleHidden), keyEquivalent: "h"
        )
        visibility.keyEquivalentModifierMask = [.control, .option]
        visibility.image = NSImage(systemSymbolName: settings.islandHidden ? "eye" : "eye.slash", accessibilityDescription: nil)
        visibility.target = self
        menu.addItem(visibility)
        menu.addItem(.separator())

        // Shows which MacBook and notch size the island adapted to.
        if let g = model?.geometry {
            let info = NSMenuItem(
                title: "\(g.modelName) · notch \(Int(g.width.rounded())) × \(Int(g.height.rounded())) pt",
                action: nil, keyEquivalent: ""
            )
            info.isEnabled = false
            menu.addItem(info)
            menu.addItem(.separator())
        }

        let hover = NSMenuItem(title: "Expand on Hover", action: #selector(toggleHover), keyEquivalent: "")
        hover.state = settings.expandOnHover ? .on : .off
        hover.target = self
        menu.addItem(hover)

        let haptics = NSMenuItem(title: "Haptic Feedback", action: #selector(toggleHaptics), keyEquivalent: "")
        haptics.state = settings.hapticsEnabled ? .on : .off
        haptics.target = self
        menu.addItem(haptics)

        let bluetooth = NSMenuItem(title: "Bluetooth Devices", action: #selector(toggleBluetooth), keyEquivalent: "")
        bluetooth.state = settings.showBluetooth ? .on : .off
        bluetooth.target = self
        menu.addItem(bluetooth)

        let calendar = NSMenuItem(title: "Calendar Events", action: #selector(toggleCalendar), keyEquivalent: "")
        calendar.state = settings.showCalendar ? .on : .off
        calendar.target = self
        menu.addItem(calendar)

        let login = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        login.target = self
        menu.addItem(login)

        menu.addItem(.separator())

        let autoUpdate = NSMenuItem(title: "Update Automatically", action: #selector(toggleAutoUpdate), keyEquivalent: "")
        autoUpdate.state = settings.autoUpdate ? .on : .off
        autoUpdate.target = self
        menu.addItem(autoUpdate)

        let checkUpdates = NSMenuItem(title: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "")
        checkUpdates.target = self
        menu.addItem(checkUpdates)

        let about = NSMenuItem(title: "About CrowSight Island", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)

        let quit = NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)

        statusItem?.menu = menu
    }

    @objc private func toggleHidden() {
        settings.islandHidden.toggle()
    }

    @objc private func toggleAutoUpdate() {
        settings.autoUpdate.toggle()
        rebuildMenu()
    }

    @objc private func checkForUpdates() {
        Task { await Updater.shared.check(userInitiated: true) }
    }

    @objc private func toggleHover() {
        settings.expandOnHover.toggle()
        rebuildMenu()
    }

    @objc private func toggleHaptics() {
        settings.hapticsEnabled.toggle()
        rebuildMenu()
    }

    @objc private func toggleBluetooth() {
        settings.showBluetooth.toggle()
        rebuildMenu()
    }

    @objc private func toggleCalendar() {
        settings.showCalendar.toggle()
        rebuildMenu()
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("CrowSight Island: login item change failed: \(error.localizedDescription)")
        }
        rebuildMenu()
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: NSAttributedString(
                string: "A free, open source Dynamic Island for the MacBook notch.",
                attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]
            ),
        ])
    }
}
