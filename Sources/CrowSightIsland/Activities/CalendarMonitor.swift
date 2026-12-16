import AppKit
import EventKit

/// The next calendar event, with an iPhone-style reminder 10 minutes before and when it starts.
@MainActor
final class CalendarMonitor: ObservableObject {
    struct Event: Equatable {
        let id: String
        let title: String
        let start: Date
        let end: Date
        let color: NSColor
        /// Link to join an online meeting (Zoom, Meet, Teams, Webex, FaceTime), if any.
        let joinURL: URL?
    }

    @Published private(set) var next: Event?
    @Published private(set) var hasAccess = false

    /// Title, minutes until start (0 = starting now) and calendar color.
    var onReminder: ((String, Int, NSColor) -> Void)?

    private let store = EKEventStore()
    private var events: [Event] = []
    private var reminded: Set<String> = []
    private var tickTask: Task<Void, Never>?

    static let leadMinutes = 10

    init() {
        Task { await requestAccess() }
    }

    private func requestAccess() async {
        guard Settings.shared.showCalendar else { return }
        let status = EKEventStore.authorizationStatus(for: .event)
        if status == .notDetermined {
            hasAccess = (try? await store.requestFullAccessToEvents()) ?? false
        } else {
            hasAccess = status == .fullAccess
        }
        guard hasAccess else { return }
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reload() }
        }
        reload()
        startTicking()
    }

    private func reload() {
        let now = Date()
        let predicate = store.predicateForEvents(withStart: now.addingTimeInterval(-3600), end: now.addingTimeInterval(36 * 3600), calendars: nil)
        events = store.events(matching: predicate)
            .filter { !$0.isAllDay && $0.status != .canceled && $0.endDate > now }
            .sorted { $0.startDate < $1.startDate }
            .map { event in
                Event(
                    id: event.eventIdentifier ?? UUID().uuidString,
                    title: event.title ?? "Event",
                    start: event.startDate,
                    end: event.endDate,
                    color: event.calendar?.color ?? .systemBlue,
                    joinURL: Self.joinURL(in: event)
                )
            }
        evaluate()
    }

    /// Checks twice a minute whether a reminder is due. Cheap: only compares dates.
    private func startTicking() {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                self?.evaluate()
            }
        }
    }

    private func evaluate() {
        let now = Date()
        let upcoming = events.first { $0.end > now }
        if upcoming != next { next = upcoming }
        guard let event = events.first(where: { $0.start > now.addingTimeInterval(-60) }) else { return }

        let minutes = Int((event.start.timeIntervalSince(now) / 60).rounded(.up))
        let soonKey = event.id + "|soon"
        let nowKey = event.id + "|now"
        if minutes <= 0, !reminded.contains(nowKey) {
            reminded.insert(nowKey)
            reminded.insert(soonKey)
            onReminder?(event.title, 0, event.color)
        } else if minutes > 0, minutes <= Self.leadMinutes, !reminded.contains(soonKey) {
            reminded.insert(soonKey)
            onReminder?(event.title, minutes, event.color)
        }
    }

    func open(_ event: Event) {
        if let url = event.joinURL {
            NSWorkspace.shared.open(url)
        } else if let url = URL(string: "ical://") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Meeting links

    private static let meetingHosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com", "webex.com", "facetime.apple.com"]

    private static func joinURL(in event: EKEvent) -> URL? {
        if let url = event.url, isMeeting(url) { return url }
        let text = [event.location, event.notes].compactMap { $0 }.joined(separator: "\n")
        guard !text.isEmpty,
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        return detector.matches(in: text, range: range).compactMap(\.url).first(where: isMeeting)
    }

    private static func isMeeting(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return meetingHosts.contains { host == $0 || host.hasSuffix("." + $0) }
    }
}
