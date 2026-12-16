import SwiftUI

enum IslandColor {
    static let green = Color(red: 0.2, green: 0.84, blue: 0.35)
    static let red = Color(red: 1, green: 0.27, blue: 0.23)
    static let orange = Color(red: 1, green: 0.62, blue: 0.04)
    static let blue = Color(red: 0.2, green: 0.6, blue: 1)
}

/// Content split around the notch: one view in the left wing, one in the right.
struct WingLayout<Leading: View, Trailing: View>: View {
    let notch: NotchGeometry
    var wing: CGFloat = IslandModel.compactWing
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 0) {
            leading
                .frame(width: wing * notch.scale - 14, alignment: .leading)
                .padding(.leading, 12)
            Spacer(minLength: notch.width)
            trailing
                .frame(width: wing * notch.scale - 14, alignment: .trailing)
                .padding(.trailing, 12)
        }
        .frame(height: notch.height + IslandModel.closedExtraHeight)
    }
}

struct CompactMediaView: View {
    @ObservedObject var media: MediaController
    let notch: NotchGeometry
    let namespace: Namespace.ID

    var body: some View {
        WingLayout(notch: notch) {
            ArtworkView(image: media.artwork, size: 22, radius: 6)
                .matchedGeometryEffect(id: "artwork", in: namespace)
        } trailing: {
            WaveformView(isPlaying: media.isPlaying, color: media.accent)
                .matchedGeometryEffect(id: "waveform", in: namespace)
        }
    }
}

struct CompactTimerView: View {
    @ObservedObject var timer: TimerController
    let notch: NotchGeometry

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            WingLayout(notch: notch) {
                TimerRing(progress: timer.progress(at: context.date), lineWidth: 2.5)
                    .frame(width: 17, height: 17)
                    .opacity(timer.isPaused ? 0.5 : 1)
            } trailing: {
                Text(TimerController.clockString(timer.remaining(at: context.date)))
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(IslandColor.orange)
                    .contentTransition(.numericText(countsDown: true))
            }
        }
    }
}

struct CompactTransientView: View {
    let activity: TransientActivity
    let notch: NotchGeometry

    var body: some View {
        switch activity {
        case .charging(let level), .lowBattery(let level), .unplugged(let level):
            battery(level: level)
        case .device(let name, let symbol, let connected):
            device(name: name, symbol: symbol, connected: connected)
        case .unlocked:
            WingLayout(notch: notch, wing: activity.wing) {
                UnlockGlyph()
            } trailing: {
                EmptyView()
            }
        case .event(let title, let minutes, let color):
            WingLayout(notch: notch, wing: activity.wing) {
                HStack(spacing: 6) {
                    Capsule()
                        .fill(Color(nsColor: color))
                        .frame(width: 3.5, height: 15)
                    Text(title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            } trailing: {
                Text(minutes <= 0 ? "Now" : "in \(minutes) min")
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Color(nsColor: color).opacity(0.95))
                    .lineLimit(1)
            }
        case .timerDone:
            WingLayout(notch: notch, wing: activity.wing) {
                Label("Timer", systemImage: "bell.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(IslandColor.orange)
                    .symbolEffect(.pulse)
            } trailing: {
                Text("Done")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
    }

    // MARK: Bluetooth

    private func device(name: String, symbol: String, connected: Bool) -> some View {
        WingLayout(notch: notch, wing: activity.wing) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .symbolEffect(.bounce, value: connected)
                Text(name)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .foregroundStyle(.white)
        } trailing: {
            Text(connected ? "Connected" : "Disconnected")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(connected ? IslandColor.blue : .white.opacity(0.55))
                .lineLimit(1)
        }
    }

    // MARK: Battery

    private func battery(level: Int) -> some View {
        WingLayout(notch: notch) {
            HStack(spacing: 4) {
                Image(systemName: batteryIcon)
                    .font(.system(size: 11, weight: .bold))
                Text(batteryLabel)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize()
            }
            .foregroundStyle(batteryLabelColor(level))
        } trailing: {
            HStack(spacing: 5) {
                Text("\(level)%")
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(batteryTint(level))
                BatteryGlyph(level: level, tint: batteryTint(level), charging: isCharging, width: 22)
            }
        }
    }

    private var isCharging: Bool {
        if case .charging = activity { return true }
        return false
    }

    private var batteryLabel: String {
        switch activity {
        case .charging: return "Charging"
        case .lowBattery: return "Low Battery"
        default: return "Battery"
        }
    }

    private var batteryIcon: String {
        switch activity {
        case .charging: return "bolt.fill"
        case .lowBattery: return "exclamationmark"
        default: return "powerplug"
        }
    }

    private func batteryTint(_ level: Int) -> Color {
        switch activity {
        case .charging: return IslandColor.green
        case .lowBattery: return IslandColor.red
        default: return level <= 20 ? IslandColor.red : .white
        }
    }

    private func batteryLabelColor(_ level: Int) -> Color {
        switch activity {
        case .charging, .lowBattery: return batteryTint(level)
        default: return .white.opacity(0.85)
        }
    }
}

/// A padlock that springs open, like Face ID unlocking on iPhone.
struct UnlockGlyph: View {
    @State private var open = false

    var body: some View {
        Image(systemName: open ? "lock.open.fill" : "lock.fill")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .contentTransition(.symbolEffect(.replace.downUp))
            .scaleEffect(open ? 1 : 0.85)
            .onAppear {
                Task {
                    try? await Task.sleep(for: .milliseconds(380))
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.55)) { open = true }
                }
            }
    }
}
