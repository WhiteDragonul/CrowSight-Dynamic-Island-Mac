// Renders the Instagram story (1080x1920) that presents CrowSight Island and all its features.
// Usage: swift scripts/make-story-features.swift <output.png> <logo.png> <compact-island.png>
import AppKit
import SwiftUI
import UniformTypeIdentifiers

let args = CommandLine.arguments
let outputPath = args.count > 1 ? args[1] : "story-whatsnew.png"
let logo = NSImage(contentsOfFile: args.count > 2 ? args[2] : "") ?? NSImage()
let compactIsland = NSImage(contentsOfFile: args.count > 3 ? args[3] : "") ?? NSImage()

let violet = Color(red: 0.52, green: 0.40, blue: 1.0)
let pink = Color(red: 1.0, green: 0.42, blue: 0.58)
let orange = Color(red: 1, green: 0.62, blue: 0.04)
let blue = Color(red: 0.2, green: 0.6, blue: 1)
let green = Color(red: 0.2, green: 0.84, blue: 0.35)

/// Same outline as the app: flat top with concave ears, rounded bottom.
struct Notch: Shape {
    var ear: CGFloat = 12
    var radius: CGFloat = 22
    func path(in r: CGRect) -> Path {
        var p = Path()
        let k: CGFloat = 0.38
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addCurve(to: CGPoint(x: r.minX + ear, y: r.minY + ear),
                   control1: CGPoint(x: r.minX + ear * 0.62, y: r.minY),
                   control2: CGPoint(x: r.minX + ear, y: r.minY + ear * 0.38))
        p.addLine(to: CGPoint(x: r.minX + ear, y: r.maxY - radius))
        p.addCurve(to: CGPoint(x: r.minX + ear + radius, y: r.maxY),
                   control1: CGPoint(x: r.minX + ear, y: r.maxY - radius * k),
                   control2: CGPoint(x: r.minX + ear + radius * k, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - ear - radius, y: r.maxY))
        p.addCurve(to: CGPoint(x: r.maxX - ear, y: r.maxY - radius),
                   control1: CGPoint(x: r.maxX - ear - radius * k, y: r.maxY),
                   control2: CGPoint(x: r.maxX - ear, y: r.maxY - radius * k))
        p.addLine(to: CGPoint(x: r.maxX - ear, y: r.minY + ear))
        p.addCurve(to: CGPoint(x: r.maxX, y: r.minY),
                   control1: CGPoint(x: r.maxX - ear, y: r.minY + ear * 0.38),
                   control2: CGPoint(x: r.maxX - ear * 0.62, y: r.minY))
        p.closeSubpath()
        return p
    }
}

/// A compact island with content in the two wings around the notch.
struct Pill<L: View, R: View>: View {
    var width: CGFloat = 600
    @ViewBuilder var leading: L
    @ViewBuilder var trailing: R
    var body: some View {
        HStack {
            leading
            Spacer()
            trailing
        }
        .padding(.horizontal, 36)
        .frame(width: width, height: 60)
        .background(Notch().fill(.black))
        .shadow(color: .black.opacity(0.5), radius: 18, y: 10)
    }
}

struct Row<Content: View>: View {
    let icon: String
    let title: String
    let subtitle: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 16) {
            content
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 24, weight: .semibold))
                Text(title).font(.system(size: 30, weight: .bold))
                Text("· " + subtitle).font(.system(size: 26, weight: .medium)).foregroundStyle(.white.opacity(0.55))
            }
            .foregroundStyle(.white)
        }
    }
}

struct BatteryIcon: View {
    let level: CGFloat
    var body: some View {
        HStack(spacing: 2) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(.white.opacity(0.4), lineWidth: 2)
                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(green).padding(4).frame(width: 44 * level)
                Image(systemName: "bolt.fill").font(.system(size: 14, weight: .black)).foregroundStyle(.white).frame(width: 44)
            }
            .frame(width: 44, height: 22)
            RoundedRectangle(cornerRadius: 2).fill(.white.opacity(0.4)).frame(width: 4, height: 8)
        }
    }
}

/// A small colored file tile, like a document icon on the shelf.
struct FileTile: View {
    let symbol: String
    let label: String
    let color: Color
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 30, weight: .semibold))
            Text(label).font(.system(size: 14, weight: .heavy))
        }
        .foregroundStyle(.white)
        .frame(width: 70, height: 80)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LinearGradient(colors: [color, color.opacity(0.7)], startPoint: .top, endPoint: .bottom))
        )
    }
}

struct Story: View {
    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 0.035, green: 0.035, blue: 0.06)
            Circle().fill(violet.opacity(0.5)).frame(width: 1100).blur(radius: 230).offset(x: -300, y: 80)
            Circle().fill(pink.opacity(0.28)).frame(width: 900).blur(radius: 230).offset(x: 400, y: 900)
            Circle().fill(violet.opacity(0.3)).frame(width: 900).blur(radius: 240).offset(x: -260, y: 1600)

            VStack(spacing: 0) {
                // Header
                HStack(spacing: 18) {
                    Image(nsImage: logo).resizable().frame(width: 76, height: 76)
                    Text("CrowSight Island")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                }
                .padding(.top, 230)

                Text("Notch-ul tău\nprinde viață.")
                    .font(.system(size: 92, weight: .bold))
                    .tracking(-2)
                    .lineSpacing(-4)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(.white)
                    .padding(.top, 20)

                Text("Dynamic Island pentru MacBook · Gratuit · Open source")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
                    .padding(.top, 14)

                VStack(spacing: 40) {
                    Row(icon: "music.note", title: "Muzică din orice aplicație", subtitle: "YouTube, Spotify") {
                        Image(nsImage: compactIsland)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 600)
                            .shadow(color: .black.opacity(0.5), radius: 18, y: 10)
                    }

                    Row(icon: "timer", title: "Timer", subtitle: "direct în notch") {
                        Pill {
                            ZStack {
                                Circle().stroke(orange.opacity(0.25), lineWidth: 5)
                                Circle().trim(from: 0, to: 0.68)
                                    .stroke(orange, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                            }
                            .frame(width: 30, height: 30)
                        } trailing: {
                            Text("4:59")
                                .font(.system(size: 26, weight: .semibold).monospacedDigit())
                                .foregroundStyle(orange)
                        }
                    }

                    Row(icon: "calendar", title: "Calendar", subtitle: "intri în call dintr-un click") {
                        Pill {
                            HStack(spacing: 10) {
                                Capsule().fill(blue).frame(width: 6, height: 28)
                                Text("Daily standup")
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                        } trailing: {
                            Text("in 5 min")
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(blue)
                        }
                    }

                    Row(icon: "airpodspro", title: "AirPods", subtitle: "conectare animată") {
                        Pill {
                            HStack(spacing: 10) {
                                Image(systemName: "airpodspro").font(.system(size: 24, weight: .semibold))
                                Text("AirPods Pro").font(.system(size: 22, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                        } trailing: {
                            Text("Connected")
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(blue)
                        }
                    }

                    Row(icon: "tray.full.fill", title: "Raft de fișiere", subtitle: "trage și dă AirDrop") {
                        HStack(spacing: 26) {
                            FileTile(symbol: "doc.richtext.fill", label: "PDF", color: Color(red: 0.95, green: 0.3, blue: 0.3))
                            FileTile(symbol: "photo.fill", label: "PNG", color: Color(red: 0.25, green: 0.7, blue: 0.95))
                            FileTile(symbol: "doc.zipper", label: "ZIP", color: Color(white: 0.55))
                            Image(systemName: "airplayaudio")
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(blue)
                                .frame(width: 70, height: 70)
                                .background(Circle().fill(blue.opacity(0.2)))
                        }
                        .padding(.horizontal, 40)
                        .frame(width: 600, height: 112)
                        .background(RoundedRectangle(cornerRadius: 34, style: .continuous).fill(.black))
                        .shadow(color: .black.opacity(0.5), radius: 18, y: 10)
                    }

                    Row(icon: "bolt.fill", title: "Încărcare", subtitle: "baterie și alerte") {
                        Pill {
                            HStack(spacing: 8) {
                                Image(systemName: "bolt.fill")
                                Text("Charging")
                            }
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(green)
                        } trailing: {
                            HStack(spacing: 10) {
                                Text("87%")
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(green)
                                BatteryIcon(level: 0.87)
                            }
                        }
                    }
                }
                .padding(.top, 54)

                Spacer()

                Text("Descarcă gratuit ↓")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 54)
                    .frame(height: 92)
                    .background(Capsule().fill(.white))
                    .padding(.bottom, 200)
            }
        }
        .frame(width: 1080, height: 1920)
        .environment(\.colorScheme, .dark)
    }
}

MainActor.assumeIsolated {
    let renderer = ImageRenderer(content: Story())
    renderer.scale = 1
    guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else { fatalError("render failed") }
    try! png.write(to: URL(fileURLWithPath: outputPath))
    print("Wrote \(outputPath) \(rep.pixelsWide)x\(rep.pixelsHigh)")
}
