import SwiftUI

struct IslandRootView: View {
    @ObservedObject var model: IslandModel
    @ObservedObject var media: MediaController
    @ObservedObject var battery: BatteryMonitor
    @Namespace private var namespace
    @State private var dropTargeted = false

    var body: some View {
        let size = model.islandSize
        let ear = model.topRadius

        ZStack(alignment: .top) {
            Color.black
            content
                .padding(.horizontal, ear)
                .frame(width: size.width + ear * 2, height: size.height, alignment: .top)
        }
        .frame(width: size.width + ear * 2, height: size.height)
        .clipShape(NotchShape(topRadius: ear, bottomRadius: model.bottomRadius))
        .contentShape(NotchShape(topRadius: ear, bottomRadius: model.bottomRadius))
        .shadow(color: .black.opacity(model.isExpanded ? 0.55 : 0), radius: 22, y: 12)
        .onTapGesture {
            if !model.isExpanded { model.expand() }
        }
        .onDrop(of: ["public.file-url"], isTargeted: $dropTargeted) { providers in
            model.shelf.accept(providers)
        }
        .onChange(of: dropTargeted) { _, targeted in
            if targeted { model.dragEntered() }
        }
        .frame(
            width: IslandWindowController.canvasSize.width,
            height: IslandWindowController.canvasSize.height,
            alignment: .top
        )
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var content: some View {
        switch model.presentation {
        case .idle:
            Color.clear
        case .media:
            CompactMediaView(media: media, notch: model.geometry, namespace: namespace)
                .transition(.islandContent)
        case .timer:
            CompactTimerView(timer: model.timer, notch: model.geometry)
                .transition(.islandContent)
        case .transient(let activity):
            CompactTransientView(activity: activity, notch: model.geometry)
                .transition(.islandContent)
        case .expanded:
            ExpandedView(
                model: model, media: media, battery: battery,
                timer: model.timer, shelf: model.shelf, namespace: namespace
            )
                .transition(.islandContent)
        }
    }
}

// MARK: - Transitions

/// Content blurs and scales in from the top edge, the way the iPhone island "pours" content out.
struct BlurFade: ViewModifier {
    var blur: CGFloat
    var opacity: Double
    var scale: CGFloat

    func body(content: Content) -> some View {
        content
            .blur(radius: blur)
            .opacity(opacity)
            .scaleEffect(scale, anchor: .top)
    }
}

extension AnyTransition {
    static var islandContent: AnyTransition {
        .asymmetric(
            insertion: .modifier(
                active: BlurFade(blur: 12, opacity: 0, scale: 0.86),
                identity: BlurFade(blur: 0, opacity: 1, scale: 1)
            )
            .animation(.islandContent.delay(0.05)),
            removal: .modifier(
                active: BlurFade(blur: 10, opacity: 0, scale: 0.92),
                identity: BlurFade(blur: 0, opacity: 1, scale: 1)
            )
            .animation(.easeOut(duration: 0.16))
        )
    }
}

// MARK: - Shared pieces

struct ArtworkView: View {
    let image: NSImage?
    let size: CGFloat
    let radius: CGFloat

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                LinearGradient(colors: [Color(white: 0.28), Color(white: 0.16)], startPoint: .top, endPoint: .bottom)
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.42, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// Animated equalizer bars, tinted with the artwork color.
/// Driven by Core Animation, so the bars move in the render server and cost the app no CPU per frame.
struct WaveformView: NSViewRepresentable {
    let isPlaying: Bool
    let color: Color
    var barCount = 4
    var maxHeight: CGFloat = 14

    private static let durations: [CFTimeInterval] = [0.42, 0.55, 0.37, 0.48, 0.6]
    private static let lows: [CGFloat] = [0.3, 0.2, 0.4, 0.25, 0.35]

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        for _ in 0..<barCount {
            let bar = CALayer()
            bar.cornerRadius = 1.5
            bar.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            view.layer?.addSublayer(bar)
        }
        return view
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSView, context: Context) -> CGSize? {
        CGSize(width: CGFloat(barCount) * 3 + CGFloat(barCount - 1) * 2.2, height: maxHeight)
    }

    func updateNSView(_ view: NSView, context: Context) {
        guard let bars = view.layer?.sublayers else { return }
        let cg = NSColor(color).cgColor
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (i, bar) in bars.enumerated() {
            bar.frame = CGRect(x: CGFloat(i) * 5.2, y: 0, width: 3, height: maxHeight)
            bar.backgroundColor = cg
        }
        CATransaction.commit()

        for (i, bar) in bars.enumerated() {
            let resting = 3 / maxHeight
            if isPlaying {
                guard bar.animation(forKey: "wave") == nil else { continue }
                let wave = CABasicAnimation(keyPath: "transform.scale.y")
                wave.fromValue = Self.lows[i % Self.lows.count]
                wave.toValue = 1
                wave.duration = Self.durations[i % Self.durations.count]
                wave.autoreverses = true
                wave.repeatCount = .infinity
                wave.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                wave.beginTime = CACurrentMediaTime() - Double(i) * 0.13
                bar.add(wave, forKey: "wave")
            } else {
                bar.removeAnimation(forKey: "wave")
                bar.transform = CATransform3DMakeScale(1, resting, 1)
            }
        }
    }
}

struct BatteryGlyph: View {
    let level: Int
    let tint: Color
    var charging = false
    var width: CGFloat = 24

    var body: some View {
        let height = width * 0.48
        HStack(spacing: 1) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height * 0.3, style: .continuous)
                    .stroke(.white.opacity(0.38), lineWidth: 1)
                RoundedRectangle(cornerRadius: height * 0.18, style: .continuous)
                    .fill(tint)
                    .padding(2)
                    .frame(width: max(5, width * CGFloat(min(level, 100)) / 100))
                if charging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: height * 0.72, weight: .black))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.5), radius: 0.5)
                        .frame(width: width)
                }
            }
            .frame(width: width, height: height)
            RoundedRectangle(cornerRadius: 1)
                .fill(.white.opacity(0.38))
                .frame(width: 1.5, height: height * 0.36)
        }
    }
}

/// Press-to-shrink button with a soft hover circle, like Control Center buttons.
struct IslandButtonStyle: ButtonStyle {
    var diameter: CGFloat = 36

    func makeBody(configuration: Configuration) -> some View {
        IslandButtonBody(configuration: configuration, diameter: diameter)
    }

    private struct IslandButtonBody: View {
        let configuration: Configuration
        let diameter: CGFloat
        @State private var hovering = false

        var body: some View {
            configuration.label
                .frame(width: diameter, height: diameter)
                .background(
                    Circle().fill(.white.opacity(configuration.isPressed ? 0.2 : (hovering ? 0.1 : 0)))
                )
                .scaleEffect(configuration.isPressed ? 0.84 : 1)
                .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: hovering)
                .contentShape(Circle())
                .onHover { hovering = $0 }
        }
    }
}
