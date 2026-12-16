import AppKit
import SwiftUI

// MARK: - Timer

struct TimerPanel: View {
    @ObservedObject var timer: TimerController

    var body: some View {
        if timer.isActive {
            running
        } else {
            presets
        }
    }

    private var presets: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "timer")
                    .foregroundStyle(IslandColor.orange)
                Text("Timer")
                    .foregroundStyle(.white)
            }
            .font(.system(size: 15, weight: .semibold))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(TimerController.presets, id: \.self) { minutes in
                    Button {
                        timer.start(minutes: minutes)
                    } label: {
                        Text("\(minutes) min")
                            .font(.system(size: 14, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                    }
                    .buttonStyle(ChipButtonStyle(tint: IslandColor.orange))
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var running: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let remaining = timer.remaining(at: context.date)
            HStack(spacing: 22) {
                ZStack {
                    TimerRing(progress: timer.progress(at: context.date), lineWidth: 7)
                    Image(systemName: timer.isPaused ? "pause.fill" : "timer")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(IslandColor.orange)
                        .contentTransition(.symbolEffect(.replace))
                }
                .frame(width: 92, height: 92)

                VStack(alignment: .leading, spacing: 2) {
                    Text(TimerController.clockString(remaining))
                        .font(.system(size: 46, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(IslandColor.orange)
                        .contentTransition(.numericText(countsDown: true))
                    Text(timer.isPaused ? "Paused" : "Ends at \(context.date.addingTimeInterval(remaining).formatted(date: .omitted, time: .shortened))")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                }

                Spacer(minLength: 0)

                HStack(spacing: 10) {
                    circleButton("plus", label: "+1", tint: .white) { timer.addMinute() }
                    circleButton(timer.isPaused ? "play.fill" : "pause.fill", tint: IslandColor.orange) {
                        timer.isPaused ? timer.resume() : timer.pause()
                    }
                    circleButton("xmark", tint: .white) { timer.cancel() }
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func circleButton(_ symbol: String, label: String? = nil, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if let label {
                    Text(label).font(.system(size: 14, weight: .bold))
                } else {
                    Image(systemName: symbol)
                        .font(.system(size: 16, weight: .bold))
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .foregroundStyle(tint)
            .frame(width: 46, height: 46)
            .background(Circle().fill(tint.opacity(0.18)))
        }
        .buttonStyle(IslandButtonStyle(diameter: 46))
    }
}

struct ChipButtonStyle: ButtonStyle {
    var tint: Color

    func makeBody(configuration: Configuration) -> some View {
        ChipBody(configuration: configuration, tint: tint)
    }

    private struct ChipBody: View {
        let configuration: Configuration
        let tint: Color
        @State private var hovering = false

        var body: some View {
            configuration.label
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(hovering ? tint.opacity(0.28) : .white.opacity(0.09))
                )
                .scaleEffect(configuration.isPressed ? 0.93 : 1)
                .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: hovering)
                .onHover { hovering = $0 }
        }
    }
}

// MARK: - Shelf

struct ShelfPanel: View {
    @ObservedObject var shelf: ShelfController

    var body: some View {
        if shelf.items.isEmpty {
            empty
        } else {
            filled
        }
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray.and.arrow.down.fill")
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
            Text("Drop files on the island to keep them here")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(.white.opacity(0.16), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
        )
    }

    private var filled: some View {
        HStack(spacing: 14) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(shelf.items, id: \.self) { url in
                        ShelfItemView(url: url, shelf: shelf)
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                }
                .padding(.vertical, 4)
            }

            VStack(spacing: 10) {
                Button { shelf.airDrop() } label: {
                    Label("AirDrop", systemImage: "airplayaudio")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(IslandColor.blue)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(IslandColor.blue.opacity(0.18)))
                }
                .buttonStyle(IslandButtonStyle(diameter: 44))
                .help("AirDrop all")

                Button { shelf.clear() } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(.white.opacity(0.1)))
                }
                .buttonStyle(IslandButtonStyle(diameter: 44))
                .help("Clear shelf")
            }
        }
        .frame(maxHeight: .infinity)
    }
}

struct ShelfItemView: View {
    let url: URL
    @ObservedObject var shelf: ShelfController
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable()
                .frame(width: 52, height: 52)
                .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
            Text(url.lastPathComponent)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: 76)
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.white.opacity(hovering ? 0.1 : 0))
        )
        .overlay(alignment: .topTrailing) {
            if hovering {
                Button { shelf.remove(url) } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, Color(white: 0.3))
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .scaleEffect(hovering ? 1.04 : 1)
        .animation(.spring(response: 0.28, dampingFraction: 0.7), value: hovering)
        .onHover { hovering = $0 }
        .onTapGesture(count: 2) { shelf.open(url) }
        .onDrag { NSItemProvider(contentsOf: url) ?? NSItemProvider() }
        .contextMenu {
            Button("Open") { shelf.open(url) }
            Button("Show in Finder") { shelf.reveal(url) }
            Button("AirDrop") { shelf.airDrop([url]) }
            Divider()
            Button("Remove from Shelf") { shelf.remove(url) }
        }
        .help(url.lastPathComponent)
    }
}
