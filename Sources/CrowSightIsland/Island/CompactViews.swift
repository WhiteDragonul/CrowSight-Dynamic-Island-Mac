import SwiftUI

/// Content split around the notch: one view in the left wing, one in the right.
struct WingLayout<Leading: View, Trailing: View>: View {
    let notch: NotchGeometry
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 0) {
            leading
                .frame(width: IslandModel.compactWing - 14, alignment: .leading)
                .padding(.leading, 12)
            Spacer(minLength: notch.width)
            trailing
                .frame(width: IslandModel.compactWing - 14, alignment: .trailing)
                .padding(.trailing, 12)
        }
        .frame(height: notch.height)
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

struct CompactTransientView: View {
    let activity: TransientActivity
    let notch: NotchGeometry

    var body: some View {
        WingLayout(notch: notch) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize()
            }
            .foregroundStyle(labelColor)
        } trailing: {
            HStack(spacing: 5) {
                Text("\(level)%")
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(tint)
                BatteryGlyph(level: level, tint: tint, charging: isCharging, width: 22)
            }
        }
    }

    private var level: Int {
        switch activity {
        case .charging(let l), .lowBattery(let l), .unplugged(let l): return l
        }
    }

    private var isCharging: Bool {
        if case .charging = activity { return true }
        return false
    }

    private var label: String {
        switch activity {
        case .charging: return "Charging"
        case .lowBattery: return "Low Battery"
        case .unplugged: return "Battery"
        }
    }

    private var icon: String {
        switch activity {
        case .charging: return "bolt.fill"
        case .lowBattery: return "exclamationmark"
        case .unplugged: return "powerplug"
        }
    }

    private var tint: Color {
        switch activity {
        case .charging: return Color(red: 0.2, green: 0.84, blue: 0.35)
        case .lowBattery: return Color(red: 1, green: 0.27, blue: 0.23)
        case .unplugged: return level <= 20 ? Color(red: 1, green: 0.27, blue: 0.23) : .white
        }
    }

    private var labelColor: Color {
        switch activity {
        case .charging: return tint
        case .lowBattery: return tint
        case .unplugged: return .white.opacity(0.85)
        }
    }
}
