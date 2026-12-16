import SwiftUI

struct ExpandedView: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var media: MediaController
    @ObservedObject var battery: BatteryMonitor
    @ObservedObject var timer: TimerController
    @ObservedObject var shelf: ShelfController
    let namespace: Namespace.ID

    var body: some View {
        VStack(spacing: 0) {
            header
            Group {
                switch model.tab {
                case .home:
                    if media.hasTrack {
                        ExpandedMediaView(media: media, namespace: namespace)
                    } else {
                        ClockView(battery: battery, calendar: model.calendar)
                    }
                case .timer:
                    TimerPanel(timer: timer)
                case .shelf:
                    ShelfPanel(shelf: shelf)
                }
            }
            .id(model.tab)
            .transition(.islandContent)
            .padding(.horizontal, 26)
            .padding(.top, 12)
            .padding(.bottom, 20)
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    /// The strip beside the notch: tabs on the left, battery on the right.
    private var header: some View {
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                tabButton(.home, symbol: media.hasTrack ? "music.note" : "clock.fill")
                tabButton(.timer, symbol: "timer", badge: timer.isActive)
                tabButton(.shelf, symbol: "tray.full.fill", badge: !shelf.items.isEmpty)
            }
            Spacer(minLength: model.geometry.width + 16)
            Button {
                model.settings.islandHidden.toggle()
            } label: {
                Image(systemName: model.settings.islandHidden ? "eye.fill" : "eye.slash.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(width: 26, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(IslandButtonStyle())
            .help(model.settings.islandHidden ? "Show the island again (⌃⌥H)" : "Tuck the island behind the notch (⌃⌥H)")
            .padding(.trailing, 6)
            if battery.hasBattery {
                HStack(spacing: 5) {
                    Text("\(battery.level)%")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.75))
                    BatteryGlyph(
                        level: battery.level,
                        tint: batteryTint,
                        charging: battery.isCharging,
                        width: 22
                    )
                }
            }
        }
        .padding(.horizontal, 20)
        .frame(height: model.geometry.height + IslandModel.closedExtraHeight)
    }

    private func tabButton(_ tab: ExpandedTab, symbol: String, badge: Bool = false) -> some View {
        let selected = model.tab == tab
        return Button {
            withAnimation(.islandContent) { model.tab = tab }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(selected ? .white : .white.opacity(0.45))
                .frame(width: 30, height: 22)
                .background(Capsule().fill(.white.opacity(selected ? 0.16 : 0)))
                .overlay(alignment: .topTrailing) {
                    if badge && !selected {
                        Circle().fill(IslandColor.orange).frame(width: 5, height: 5).offset(x: -5, y: 3)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var batteryTint: Color {
        if battery.isCharging || battery.isOnAC { return IslandColor.green }
        if battery.level <= 20 { return IslandColor.red }
        return .white
    }
}

// MARK: - Media

struct ExpandedMediaView: View {
    @ObservedObject var media: MediaController
    let namespace: Namespace.ID

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            ArtworkView(image: media.artwork, size: 104, radius: 20)
                .matchedGeometryEffect(id: "artwork", in: namespace)
                .shadow(color: media.accent.opacity(0.45), radius: 18, y: 6)
                .scaleEffect(media.isPlaying ? 1 : 0.92)
                .onTapGesture { media.openPlayer() }

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(media.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(media.artist)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                    WaveformView(isPlaying: media.isPlaying, color: media.accent, maxHeight: 16)
                        .matchedGeometryEffect(id: "waveform", in: namespace)
                        .padding(.top, 3)
                }

                Spacer(minLength: 8)
                ProgressScrubber(media: media)
                Spacer(minLength: 6)

                HStack(spacing: 22) {
                    Button(action: media.previous) {
                        Image(systemName: "backward.fill").font(.system(size: 17, weight: .semibold))
                    }
                    Button(action: media.togglePlayPause) {
                        Image(systemName: media.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 24, weight: .semibold))
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(IslandButtonStyle(diameter: 42))
                    Button(action: media.next) {
                        Image(systemName: "forward.fill").font(.system(size: 17, weight: .semibold))
                    }
                }
                .buttonStyle(IslandButtonStyle())
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
            }
            .frame(height: 112)
        }
        .animation(.islandContent, value: media.isPlaying)
    }
}

/// Apple Music style scrubber: thin bar that thickens while you hover or drag.
struct ProgressScrubber: View {
    @ObservedObject var media: MediaController
    @State private var dragFraction: Double?
    @State private var hovering = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let duration = max(media.duration, 1)
            let fraction = dragFraction ?? min(1, media.livePosition(at: context.date) / duration)
            let active = hovering || dragFraction != nil

            HStack(spacing: 10) {
                Text(Self.clock(fraction * media.duration))
                    .frame(width: 34, alignment: .leading)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.2))
                        Capsule()
                            .fill(.white.opacity(active ? 1 : 0.85))
                            .frame(width: max(0, geo.size.width * fraction))
                    }
                    .frame(height: active ? 8 : 5)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                dragFraction = min(1, max(0, value.location.x / geo.size.width))
                            }
                            .onEnded { _ in
                                if let dragFraction { media.seek(to: dragFraction * media.duration) }
                                dragFraction = nil
                            }
                    )
                }
                .frame(height: 14)
                .onHover { hovering = $0 }
                Text("-" + Self.clock(max(0, media.duration - fraction * media.duration)))
                    .frame(width: 40, alignment: .trailing)
            }
            .font(.system(size: 10.5, weight: .medium).monospacedDigit())
            .foregroundStyle(.white.opacity(0.5))
            .animation(.spring(response: 0.3, dampingFraction: 0.75), value: active)
        }
    }

    /// Formats seconds as m:ss.
    static func clock(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "0:00" }
        let total = Int(seconds.rounded(.down))
        let secs = total % 60
        return "\(total / 60):" + (secs < 10 ? "0\(secs)" : "\(secs)")
    }
}

// MARK: - Clock (nothing playing)

struct ClockView: View {
    @ObservedObject var battery: BatteryMonitor
    @ObservedObject var calendar: CalendarMonitor

    var body: some View {
        HStack(alignment: .center) {
            TimelineView(.everyMinute) { context in
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.date, format: .dateTime.hour().minute())
                        .font(.system(size: 50, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                    Text(context.date, format: .dateTime.weekday(.wide).day().month(.wide))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            Spacer(minLength: 16)
            if let event = calendar.next {
                EventCard(event: event) { calendar.open(event) }
            } else if battery.hasBattery {
                BatteryRing(level: battery.level, charging: battery.isCharging || battery.isOnAC)
            }
        }
        .frame(maxHeight: .infinity)
    }
}

/// The next calendar event, with a Join button for online meetings.
struct EventCard: View {
    let event: CalendarMonitor.Event
    let action: () -> Void

    var body: some View {
        TimelineView(.everyMinute) { context in
            HStack(alignment: .top, spacing: 10) {
                Capsule()
                    .fill(Color(nsColor: event.color))
                    .frame(width: 4)
                VStack(alignment: .leading, spacing: 3) {
                    Text(Self.when(event, now: context.date))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Color(nsColor: event.color))
                    Text(event.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text("\(event.start.formatted(date: .omitted, time: .shortened)) – \(event.end.formatted(date: .omitted, time: .shortened))")
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.5))
                    if event.joinURL != nil {
                        Button(action: action) {
                            Label("Join", systemImage: "video.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .frame(height: 24)
                                .background(Capsule().fill(IslandColor.green))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 3)
                    }
                }
            }
            .frame(width: 190, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
        }
    }

    static func when(_ event: CalendarMonitor.Event, now: Date) -> String {
        if event.start <= now { return "NOW" }
        let minutes = Int((event.start.timeIntervalSince(now) / 60).rounded(.up))
        if minutes < 60 { return "IN \(minutes) MIN" }
        if Calendar.current.isDateInToday(event.start) { return "LATER TODAY" }
        return "TOMORROW"
    }
}

struct BatteryRing: View {
    let level: Int
    let charging: Bool
    @State private var appeared = false

    var body: some View {
        let tint: Color = charging
            ? Color(red: 0.2, green: 0.84, blue: 0.35)
            : (level <= 20 ? Color(red: 1, green: 0.27, blue: 0.23) : .white)
        ZStack {
            Circle().stroke(tint.opacity(0.18), lineWidth: 6)
            Circle()
                .trim(from: 0, to: appeared ? CGFloat(level) / 100 : 0)
                .stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Image(systemName: charging ? "bolt.fill" : "laptopcomputer")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(tint)
                Text("\(level)%")
                    .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
            }
        }
        .frame(width: 70, height: 70)
        .onAppear {
            withAnimation(.spring(response: 0.9, dampingFraction: 0.85).delay(0.1)) { appeared = true }
        }
    }
}
