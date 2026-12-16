import AppKit
import Combine
import SwiftUI

/// Borderless panel that sits above the menu bar, on every Space and over full-screen apps.
final class IslandPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        isMovable = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        ignoresMouseEvents = true
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Lets clicks reach SwiftUI controls without first focusing the panel.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class IslandWindowController {
    /// The panel is fixed in size and larger than the biggest island, so the spring
    /// animation happens entirely in SwiftUI and the window never has to resize.
    static let canvasSize = CGSize(width: 760, height: 280)

    private let model: IslandModel
    private let panel: IslandPanel
    private var monitors: [Any] = []
    private var cancellables: Set<AnyCancellable> = []
    private weak var screen: NSScreen?

    init(model: IslandModel) {
        self.model = model
        panel = IslandPanel(contentRect: NSRect(origin: .zero, size: Self.canvasSize))
        let host = FirstMouseHostingView(rootView: IslandRootView(model: model, media: model.media, battery: model.battery))
        host.frame = NSRect(origin: .zero, size: Self.canvasSize)
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
    }

    func show() {
        reposition()
        panel.orderFrontRegardless()
        startPointerTracking()

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.reposition() }
            .store(in: &cancellables)

        // When the island changes size, recheck whether the pointer is over it.
        model.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updatePointer(NSEvent.mouseLocation) }
            .store(in: &cancellables)
    }

    /// The built-in display with the notch, or the main display.
    private func targetScreen() -> NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens.first
    }

    private func reposition() {
        guard let screen = targetScreen() else { return }
        self.screen = screen
        model.update(geometry: NotchGeometry(screen: screen))
        let size = Self.canvasSize
        let origin = NSPoint(x: screen.frame.midX - size.width / 2, y: screen.frame.maxY - size.height)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
    }

    // MARK: - Pointer tracking

    private func startPointerTracking() {
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.updatePointer(NSEvent.mouseLocation) }
        }) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            self?.updatePointer(NSEvent.mouseLocation)
            return event
        }) {
            monitors.append(local)
        }
    }

    /// Island rectangle in screen coordinates.
    private func islandRect(padding: CGFloat) -> NSRect {
        guard let screen else { return .zero }
        let size = model.islandSize
        return NSRect(
            x: screen.frame.midX - size.width / 2 - padding,
            y: screen.frame.maxY - size.height - padding,
            width: size.width + padding * 2,
            height: size.height + padding + 1
        )
    }

    private func updatePointer(_ location: NSPoint) {
        // Fast path: the pointer is well below the island and nothing is hovered, so there is nothing to do.
        if let screen, location.y < screen.frame.maxY - Self.canvasSize.height, !model.isHovering, panel.ignoresMouseEvents {
            return
        }
        // A little slack when open, so a small overshoot of the pointer does not close it.
        let padding: CGFloat = model.isExpanded ? 14 : 4
        let inside = islandRect(padding: padding).contains(location)
        let ignores = !islandRect(padding: 0).contains(location)
        if panel.ignoresMouseEvents != ignores { panel.ignoresMouseEvents = ignores }
        if inside {
            model.pointerEntered()
        } else {
            model.pointerExited()
        }
    }
}
