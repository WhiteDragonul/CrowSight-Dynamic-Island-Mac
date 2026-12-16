import AppKit
import Combine
import SwiftUI

/// Size of the physical notch, in points. On Macs without a notch a virtual one is used.
struct NotchGeometry: Equatable {
    var width: CGFloat
    var height: CGFloat
    var hasPhysicalNotch: Bool

    static let fallback = NotchGeometry(width: 190, height: 32, hasPhysicalNotch: false)

    init(width: CGFloat, height: CGFloat, hasPhysicalNotch: Bool) {
        self.width = width
        self.height = height
        self.hasPhysicalNotch = hasPhysicalNotch
    }

    init(screen: NSScreen) {
        let top = screen.safeAreaInsets.top
        if top > 0,
           let left = screen.auxiliaryTopLeftArea?.width,
           let right = screen.auxiliaryTopRightArea?.width {
            self.init(width: screen.frame.width - left - right, height: top, hasPhysicalNotch: true)
        } else {
            let menuBar = screen.frame.maxY - screen.visibleFrame.maxY
            self.init(width: 190, height: max(menuBar, 24), hasPhysicalNotch: false)
        }
    }
}

/// A short, high-priority event, like on iPhone when you plug in the charger.
enum TransientActivity: Equatable {
    case charging(level: Int)
    case lowBattery(level: Int)
    case unplugged(level: Int)
}

enum IslandPresentation: Equatable {
    case idle
    case transient(TransientActivity)
    case media
    case expanded
}

@MainActor
final class IslandModel: ObservableObject {
    @Published private(set) var geometry: NotchGeometry = .fallback
    @Published private(set) var isExpanded = false
    @Published private(set) var isHovering = false
    @Published private(set) var transient: TransientActivity?

    let media = MediaController()
    let battery = BatteryMonitor()
    let settings = Settings.shared

    /// Wing width on each side of the notch in compact mode.
    static let compactWing: CGFloat = 72
    /// Extra width on each side when idle, so the island reads as slightly longer than the notch.
    static let idleWing: CGFloat = 9
    static let expandedSize = CGSize(width: 560, height: 196)

    private var transientTask: Task<Void, Never>?
    private var hoverTask: Task<Void, Never>?
    private var collapseTask: Task<Void, Never>?
    private var cancellables: Set<AnyCancellable> = []

    init() {
        battery.onEvent = { [weak self] event in
            self?.show(event)
        }
        // Re-publish nested changes so the window controller can resize the hit area.
        media.objectWillChange
            .sink { [weak self] in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    func update(geometry: NotchGeometry) {
        guard geometry != self.geometry else { return }
        self.geometry = geometry
    }

    // MARK: - Derived state

    var presentation: IslandPresentation {
        if isExpanded { return .expanded }
        if let transient { return .transient(transient) }
        if media.isVisible { return .media }
        return .idle
    }

    /// Target size of the black island for the current presentation.
    var islandSize: CGSize {
        let g = geometry
        switch presentation {
        case .expanded:
            return CGSize(width: max(Self.expandedSize.width, g.width + 280), height: Self.expandedSize.height)
        case .transient, .media:
            return CGSize(width: g.width + Self.compactWing * 2, height: g.height)
        case .idle:
            let grow: CGFloat = isHovering ? 6 : 0
            return CGSize(width: g.width + (Self.idleWing + grow) * 2, height: g.height + grow / 2)
        }
    }

    var bottomRadius: CGFloat {
        switch presentation {
        case .expanded: return 34
        case .transient, .media: return 14
        case .idle: return 11
        }
    }

    var topRadius: CGFloat {
        presentation == .expanded ? 14 : 7
    }

    // MARK: - Interaction

    func pointerEntered() {
        collapseTask?.cancel()
        guard !isHovering else { return }
        withAnimation(.islandHover) { isHovering = true }
        guard !isExpanded, settings.expandOnHover else { return }
        hoverTask?.cancel()
        hoverTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(170))
            guard !Task.isCancelled else { return }
            self?.expand()
        }
    }

    func pointerExited() {
        hoverTask?.cancel()
        guard isHovering else { return }
        withAnimation(.islandHover) { isHovering = false }
        guard isExpanded else { return }
        collapseTask?.cancel()
        collapseTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(240))
            guard !Task.isCancelled else { return }
            self?.collapse()
        }
    }

    func expand() {
        guard !isExpanded else { return }
        Haptics.tap()
        withAnimation(.islandOpen) { isExpanded = true }
    }

    func collapse() {
        guard isExpanded else { return }
        withAnimation(.islandClose) { isExpanded = false }
    }

    func toggle() {
        isExpanded ? collapse() : expand()
    }

    // MARK: - Transient activities

    func show(_ activity: TransientActivity, for seconds: Double = 3.2) {
        transientTask?.cancel()
        withAnimation(.islandOpen) { transient = activity }
        transientTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            withAnimation(.islandClose) { self?.transient = nil }
        }
    }
}

extension Animation {
    /// Opening: quick with a small, Apple-like overshoot.
    static let islandOpen = Animation.spring(response: 0.46, dampingFraction: 0.74, blendDuration: 0)
    /// Closing: a bit faster and without bounce, like the iPhone island settling back.
    static let islandClose = Animation.spring(response: 0.40, dampingFraction: 0.88, blendDuration: 0)
    /// Content state changes inside the island.
    static let islandContent = Animation.spring(response: 0.38, dampingFraction: 0.82, blendDuration: 0)
    static let islandHover = Animation.spring(response: 0.30, dampingFraction: 0.62, blendDuration: 0)
}
