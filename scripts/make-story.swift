// Renders the Instagram story (1080x1920) used to promote CrowSight Island.
// Usage: swift scripts/make-story.swift <output.png> <logo.png> <screenshot.png> <compact-island.png>
import AppKit
import SwiftUI

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "story.png"
let iconPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : ""
let screenshotPath = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : ""
let compactPath = CommandLine.arguments.count > 4 ? CommandLine.arguments[4] : ""

/// The screenshot cropped to the island and the menu bar around it.
let screenshot: NSImage = {
    guard let image = NSImage(contentsOfFile: screenshotPath),
          let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return NSImage() }
    // Island spans x 620...1380 in the 2000x550 capture; keep some menu bar on each side.
    let crop = CGRect(x: 520, y: 0, width: 960, height: 330)
    guard let cropped = cg.cropping(to: crop) else { return image }
    return NSImage(cgImage: cropped, size: crop.size)
}()

// MARK: - Palette

let violet = Color(red: 0.52, green: 0.40, blue: 1.0)
let pink = Color(red: 1.0, green: 0.42, blue: 0.58)
let green = Color(red: 0.2, green: 0.84, blue: 0.35)

// MARK: - Island pieces (same look as the app, scaled up)

struct Notch: Shape {
    var ear: CGFloat
    var radius: CGFloat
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

struct Artwork: View {
    let size: CGFloat
    var body: some View {
        ZStack {
            LinearGradient(colors: [pink, violet], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle()
                .fill(.white.opacity(0.22))
                .frame(width: size * 0.7)
                .offset(x: size * 0.28, y: size * 0.3)
            Circle()
                .fill(Color(red: 1, green: 0.8, blue: 0.4).opacity(0.85))
                .frame(width: size * 0.32)
                .offset(x: -size * 0.18, y: -size * 0.16)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.2, style: .continuous))
    }
}

struct Bars: View {
    let heights: [CGFloat]
    let width: CGFloat
    var body: some View {
        HStack(spacing: width * 0.75) {
            ForEach(heights.indices, id: \.self) { i in
                Capsule()
                    .fill(LinearGradient(colors: [pink, violet], startPoint: .top, endPoint: .bottom))
                    .frame(width: width, height: heights[i])
            }
        }
    }
}

struct Battery: View {
    let level: CGFloat
    let w: CGFloat
    var body: some View {
        HStack(spacing: 2) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: w * 0.14, style: .continuous)
                    .stroke(.white.opacity(0.4), lineWidth: 2)
                RoundedRectangle(cornerRadius: w * 0.09, style: .continuous)
                    .fill(green)
                    .padding(4)
                    .frame(width: w * level)
                Image(systemName: "bolt.fill")
                    .font(.system(size: w * 0.32, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: w)
            }
            .frame(width: w, height: w * 0.48)
            RoundedRectangle(cornerRadius: 2)
                .fill(.white.opacity(0.4))
                .frame(width: 4, height: w * 0.17)
        }
    }
}

/// The expanded island with the music player, as it opens from the notch.
struct ExpandedIsland: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Mie, 16 dec.")
                Spacer()
                Text("87%")
            }
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(.white.opacity(0.55))
            .padding(.horizontal, 44)
            .frame(height: 58)

            HStack(spacing: 30) {
                Artwork(size: 172)
                    .shadow(color: violet.opacity(0.7), radius: 34, y: 10)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Midnight Drive")
                                .font(.system(size: 30, weight: .semibold))
                                .foregroundStyle(.white)
                            Text("Nova Lights")
                                .font(.system(size: 24, weight: .medium))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        Spacer()
                        Bars(heights: [16, 30, 22, 34], width: 6).padding(.top, 6)
                    }
                    Spacer()
                    HStack(spacing: 14) {
                        Text("1:24")
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.2))
                            Capsule().fill(.white).frame(width: 150)
                        }
                        .frame(height: 9)
                        Text("-2:07")
                    }
                    .font(.system(size: 18, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.5))
                    Spacer()
                    HStack(spacing: 54) {
                        Image(systemName: "backward.fill").font(.system(size: 30, weight: .semibold))
                        Image(systemName: "pause.fill").font(.system(size: 42, weight: .semibold))
                        Image(systemName: "forward.fill").font(.system(size: 30, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                }
                .frame(height: 186)
            }
            .padding(.horizontal, 44)
            .padding(.top, 18)
            Spacer(minLength: 0)
        }
        .frame(width: 780, height: 320)
        .background(Color.black)
        .clipShape(Notch(ear: 22, radius: 60))
        .shadow(color: .black.opacity(0.7), radius: 40, y: 20)
    }
}

/// A compact pill with content in the left and right wings.
struct CompactPill<L: View, R: View>: View {
    let width: CGFloat
    @ViewBuilder var leading: L
    @ViewBuilder var trailing: R
    var body: some View {
        HStack {
            leading
            Spacer()
            trailing
        }
        .padding(.horizontal, 26)
        .frame(width: width, height: 64)
        .background(Capsule().fill(.black))
        .overlay(Capsule().stroke(.white.opacity(0.08), lineWidth: 1.5))
        .shadow(color: .black.opacity(0.5), radius: 20, y: 10)
    }
}

struct Chip: View {
    let icon: String
    let text: String
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 26, weight: .semibold))
            Text(text).font(.system(size: 28, weight: .semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 28)
        .frame(height: 72)
        .background(Capsule().fill(.white.opacity(0.09)))
        .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1.5))
    }
}

// MARK: - Story

struct Story: View {
    var body: some View {
        ZStack(alignment: .top) {
            // Background with soft color glows.
            Color(red: 0.035, green: 0.035, blue: 0.06)
            Circle().fill(violet.opacity(0.55)).frame(width: 1100).blur(radius: 220).offset(x: -260, y: 180)
            Circle().fill(pink.opacity(0.35)).frame(width: 900).blur(radius: 220).offset(x: 380, y: 760)
            Circle().fill(violet.opacity(0.3)).frame(width: 900).blur(radius: 240).offset(x: -200, y: 1500)

            VStack(spacing: 0) {
                // Real screenshot of the island, cropped around the notch.
                VStack(spacing: 18) {
                    Image(nsImage: screenshot)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 1000)
                        .clipShape(RoundedRectangle(cornerRadius: 40, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 40, style: .continuous)
                                .stroke(.white.opacity(0.16), lineWidth: 2)
                        )
                        .shadow(color: .black.opacity(0.6), radius: 40, y: 20)
                }
                .padding(.top, 220)

                // Headline
                VStack(spacing: 22) {
                    Text("Notch-ul tău\nprinde viață.")
                        .font(.system(size: 104, weight: .bold))
                        .tracking(-2)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white)
                        .lineSpacing(-6)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Dynamic Island pentru MacBook.\nGratuit. Open source.")
                        .font(.system(size: 38, weight: .medium))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white.opacity(0.65))
                        .lineSpacing(6)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 70)

                // Compact live activities
                VStack(spacing: 22) {
                    // Real compact island, cut out of a screenshot.
                    Image(nsImage: NSImage(contentsOfFile: compactPath) ?? NSImage())
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 640)
                        .shadow(color: .black.opacity(0.5), radius: 20, y: 10)
                    CompactPill(width: 640) {
                        HStack(spacing: 8) {
                            Image(systemName: "bolt.fill")
                            Text("Charging")
                        }
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(green)
                    } trailing: {
                        HStack(spacing: 10) {
                            Text("87%")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(green)
                            Battery(level: 0.87, w: 46)
                        }
                    }
                }
                .padding(.top, 56)

                HStack(spacing: 16) {
                    Chip(icon: "music.note", text: "Muzică")
                    Chip(icon: "bolt.fill", text: "Baterie")
                }
                .padding(.top, 50)

                Spacer()

                // Call to action
                VStack(spacing: 18) {
                    HStack(spacing: 18) {
                        Image(nsImage: NSImage(contentsOfFile: iconPath) ?? NSImage())
                            .resizable()
                            .frame(width: 92, height: 92)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("CrowSight Island")
                                .font(.system(size: 36, weight: .bold))
                                .foregroundStyle(.white)
                            Text("macOS 14+ · Apple silicon & Intel")
                                .font(.system(size: 24, weight: .medium))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                    Text("Descarcă gratuit ↓")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 54)
                        .frame(height: 92)
                        .background(Capsule().fill(.white))
                        .padding(.top, 10)
                }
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
    guard let image = renderer.nsImage,
          let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        fatalError("render failed")
    }
    try! png.write(to: URL(fileURLWithPath: outputPath))
    print("Wrote \(outputPath) \(rep.pixelsWide)x\(rep.pixelsHigh)")
}
