import AppKit
import Combine
import SwiftUI

/// Size of the physical notch, in points. On Macs without a notch a virtual one is used.
struct NotchGeometry: Equatable {
    var width: CGFloat
    var height: CGFloat
    var hasPhysicalNotch: Bool
    /// Built-in display diagonal in inches, from its physical size. 0 when unknown.
    var diagonal: CGFloat = 0

    /// How much bigger this notch is than the 32 pt MacBook Air notch. The 14" and 16"
    /// MacBook Pro have a taller notch, so the island's wings and corners grow with it.
    var scale: CGFloat { max(1, height / 32) }

    /// The detected MacBook, matched by screen diagonal and notch height.
    var modelName: String {
        guard hasPhysicalNotch, diagonal > 0 else { return "Mac" }
        let isPro = height >= 35
        let sizes: [(CGFloat, String)] = isPro
            ? [(14.2, "MacBook Pro 14″"), (16.2, "MacBook Pro 16″")]
            : [(13.6, "MacBook Air 13″"), (15.3, "MacBook Air 15″")]
        return sizes.min { abs($0.0 - diagonal) < abs($1.0 - diagonal) }?.1 ?? "MacBook"
    }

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
            if let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
                let mm = CGDisplayScreenSize(CGDirectDisplayID(number.uint32Value))
                diagonal = (mm.width * mm.width + mm.height * mm.height).squareRoot() / 25.4
            }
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
    case device(name: String, symbol: String, connected: Bool)
    case timerDone
    case unlocked
    case event(title: String, minutes: Int, color: NSColor)

    /// Width of each wing beside the notch while this activity shows.
    var wing: CGFloat {
        switch self {
        case .device: return 118
        case .timerDone: return 84
        case .unlocked: return 40
        case .event: return 104
        default: return IslandModel.compactWing
        }
    }
}

enum IslandPresentation: Equatable {
    case idle
    case transient(TransientActivity)
    case timer
    case media
    case expanded
}

enum ExpandedTab: String, CaseIterable {
    case home
    case timer
    case shelf
}

@MainActor
final class IslandModel: ObservableObject {
    @Published private(set) var geometry: NotchGeometry = .fallback
    @Published private(set) var isExpanded = false
    @Published private(set) var isHovering = false
    @Published private(set) var transient: TransientActivity?
    @Published var tab: ExpandedTab = .home

    let media = MediaController()
    let battery = BatteryMonitor()
    let timer = TimerController()
    let shelf = ShelfController()
    let calendar = CalendarMonitor()
    let bluetooth = BluetoothMonitor()
    let settings = Settings.shared

    /// Wing width on each side of the notch in compact mode.
    nonisolated static let compactWing: CGFloat = 72
    /// Extra width on each side when idle, so the island reads as slightly longer than the notch.
    static let idleWing: CGFloat = 9
    /// The island hangs this much below the notch so the notch's own edge never peeks out.
    nonisolated static let closedExtraHeight: CGFloat = 2
    static let expandedSize = CGSize(width: 560, height: 196)

    private var transientTask: Task<Void, Never>?
    private var hoverTask: Task<Void, Never>?
    private var collapseTask: Task<Void, Never>?
    private var cancellables: Set<AnyCancellable> = []

    init() {
        battery.onEvent = { [weak self] event in
            self?.show(event)
        }
        bluetooth.onEvent = { [weak self] name, symbol, connected in
            guard let self, self.settings.showBluetooth else { return }
            self.show(.device(name: name, symbol: symbol, connected: connected), for: 3)
        }
        timer.onFinish = { [weak self] in
            NSSound(named: "Glass")?.play()
            Haptics.tap()
            self?.show(.timerDone, for: 6)
        }
        calendar.onReminder = { [weak self] title, minutes, color in
            guard let self, self.settings.showCalendar else { return }
            Haptics.tap()
            self.show(.event(title: title, minutes: minutes, color: color), for: 7)
        }
        DistributedNotificationCenter.default().addObserver(
            forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                // Let the desktop appear first, then play the lock animation.
                _ = Task { [weak self] in
                    try? await Task.sleep(for: .milliseconds(350))
                    self?.show(.unlocked, for: 1.6)
                }
            }
        }
        timer.onStart = { [weak self] in
            self?.tab = .timer
        }
        // Re-publish nested changes so the window controller can resize the hit area.
        media.objectWillChange
            .merge(with: timer.objectWillChange, shelf.objectWillChange, calendar.objectWillChange)
            .sink { [weak self] in self?.objectWillChange.send() }
            .store(in: &cancellables)
        settings.$islandHidden
            .dropFirst()
            .removeDuplicates()
            .sink { [weak self] hidden in
                guard let self else { return }
                withAnimation(hidden ? .islandClose : .islandOpen) {
                    self.objectWillChange.send()
                    if hidden { self.isExpanded = false }
                }
            }
            .store(in: &cancellables)
    }

    func update(geometry: NotchGeometry) {
        guard geometry != self.geometry else { return }
        self.geometry = geometry
    }

    // MARK: - Derived state

    var presentation: IslandPresentation {
        if isExpanded { return .expanded }
        // Hidden with the eye button: the island stays tucked behind the notch.
        if settings.islandHidden { return .idle }
        if let transient { return .transient(transient) }
        if timer.isActive { return .timer }
        if media.isVisible { return .media }
        return .idle
    }

    /// Target size of the black island for the current presentation.
    var islandSize: CGSize {
        let g = geometry
        switch presentation {
        case .expanded:
            return CGSize(width: max(Self.expandedSize.width, g.width + 280), height: Self.expandedSize.height)
        case .transient(let activity):
            return CGSize(width: g.width + activity.wing * g.scale * 2, height: g.height + Self.closedExtraHeight)
        case .timer, .media:
            return CGSize(width: g.width + Self.compactWing * g.scale * 2, height: g.height + Self.closedExtraHeight)
        case .idle:
            // Tucked behind the notch; it peeks out on hover so it is easy to find and click.
            if settings.islandHidden {
                let peek: CGFloat = isHovering ? 8 : 0
                return CGSize(width: g.width + peek * 2, height: g.height + peek / 2)
            }
            let grow: CGFloat = isHovering ? 6 : 0
            return CGSize(
                width: g.width + (Self.idleWing * g.scale + grow) * 2,
                height: g.height + Self.closedExtraHeight + grow / 2
            )
        }
    }

    var bottomRadius: CGFloat {
        switch presentation {
        case .expanded: return 34
        case .transient, .timer, .media: return 14 * geometry.scale
        case .idle: return 11 * geometry.scale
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
        guard !isExpanded, settings.expandOnHover, !settings.islandHidden else { return }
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
        if timer.isActive && !media.hasTrack { tab = .timer }
        Haptics.tap()
        withAnimation(.islandOpen) { isExpanded = true }
    }

    func collapse() {
        guard isExpanded else { return }
        withAnimation(.islandClose) { isExpanded = false }
    }

    /// Files dragged over the island: open the shelf so they can be dropped there.
    func dragEntered() {
        collapseTask?.cancel()
        withAnimation(.islandContent) { tab = .shelf }
        expand()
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
