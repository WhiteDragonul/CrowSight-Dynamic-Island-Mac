// Draws the app icon (a dark squircle with a glowing island) and writes an .iconset folder.
// Usage: swift scripts/make-icon.swift <output.iconset>
import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.iconset")
try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func draw(size: CGFloat) -> Data? {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = size / 1024

    // macOS icon grid: 824pt squircle centered in 1024.
    let body = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    let squircle = NSBezierPath(roundedRect: body, xRadius: 185 * s, yRadius: 185 * s)

    NSGraphicsContext.current?.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
    shadow.shadowBlurRadius = 24 * s
    shadow.shadowOffset = NSSize(width: 0, height: -10 * s)
    shadow.set()
    NSGradient(colors: [
        NSColor(srgbRed: 0.20, green: 0.22, blue: 0.30, alpha: 1),
        NSColor(srgbRed: 0.05, green: 0.05, blue: 0.08, alpha: 1),
    ])!.draw(in: squircle, angle: -90)
    NSGraphicsContext.current?.restoreGraphicsState()

    // Soft color glow behind the island.
    NSGradient(colors: [
        NSColor(srgbRed: 0.45, green: 0.35, blue: 1.0, alpha: 0.55),
        NSColor(srgbRed: 0.45, green: 0.35, blue: 1.0, alpha: 0),
    ])!.draw(in: NSBezierPath(ovalIn: NSRect(x: 170 * s, y: 380 * s, width: 684 * s, height: 360 * s)), relativeCenterPosition: .zero)

    // The island pill.
    let pill = NSRect(x: 232 * s, y: 520 * s, width: 560 * s, height: 150 * s)
    NSColor.black.setFill()
    NSBezierPath(roundedRect: pill, xRadius: 75 * s, yRadius: 75 * s).fill()

    // Album art square and waveform inside the pill.
    let art = NSRect(x: 278 * s, y: 553 * s, width: 84 * s, height: 84 * s)
    NSGradient(colors: [
        NSColor(srgbRed: 1.0, green: 0.42, blue: 0.55, alpha: 1),
        NSColor(srgbRed: 0.55, green: 0.33, blue: 1.0, alpha: 1),
    ])!.draw(in: NSBezierPath(roundedRect: art, xRadius: 22 * s, yRadius: 22 * s), angle: -45)

    let heights: [CGFloat] = [40, 72, 54, 86, 46]
    for (i, h) in heights.enumerated() {
        let bar = NSRect(x: (606 + CGFloat(i) * 28) * s, y: (595 - h / 2) * s, width: 14 * s, height: h * s)
        NSColor(srgbRed: 0.62, green: 0.55, blue: 1.0, alpha: 1).setFill()
        NSBezierPath(roundedRect: bar, xRadius: 7 * s, yRadius: 7 * s).fill()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = CGFloat(base * scale)
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try draw(size: px)?.write(to: output.appendingPathComponent(name))
    }
}
print("Wrote \(output.path)")
