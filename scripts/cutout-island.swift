// Cuts the black island out of a screenshot: the wallpaper around it becomes transparent
// and the result is cropped to the island.
// Usage: swift scripts/cutout-island.swift <input.png> <output.png>
import AppKit

let args = CommandLine.arguments
guard args.count == 3,
      let source = NSBitmapImageRep(data: try Data(contentsOf: URL(fileURLWithPath: args[1]))) else {
    fatalError("usage: cutout-island.swift <input.png> <output.png>")
}

let w = source.pixelsWide, h = source.pixelsHigh
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: w * 4, bitsPerPixel: 32
)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
source.draw(in: NSRect(x: 0, y: 0, width: w, height: h))
NSGraphicsContext.restoreGraphicsState()

let px = rep.bitmapData!
func brightness(_ x: Int, _ y: Int) -> Int {
    let i = (y * w + x) * 4
    return max(Int(px[i]), Int(px[i + 1]), Int(px[i + 2]))
}

// Flood fill from the border through anything that is not island black.
let threshold = 26
var outside = [Bool](repeating: false, count: w * h)
var stack: [(Int, Int)] = []
for x in 0..<w { stack.append((x, 0)); stack.append((x, h - 1)) }
for y in 0..<h { stack.append((0, y)); stack.append((w - 1, y)) }
while let (x, y) = stack.popLast() {
    guard x >= 0, y >= 0, x < w, y < h, !outside[y * w + x], brightness(x, y) > threshold else { continue }
    outside[y * w + x] = true
    stack.append(contentsOf: [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)])
}

// Keep only the island: the part that is not outside and is connected to the center.
// This drops other dark areas, like the display's rounded corners.
var island = [Bool](repeating: false, count: w * h)
stack = [(w / 2, h / 2)]
while let (x, y) = stack.popLast() {
    guard x >= 0, y >= 0, x < w, y < h, !island[y * w + x], !outside[y * w + x] else { continue }
    island[y * w + x] = true
    stack.append(contentsOf: [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)])
}
for i in 0..<(w * h) where !island[i] { outside[i] = true }

// Clear the outside, keep a soft edge where the island meets it.
var minX = w, maxX = 0, minY = h, maxY = 0
for y in 0..<h {
    for x in 0..<w {
        let i = (y * w + x) * 4
        if outside[y * w + x] {
            px[i] = 0; px[i + 1] = 0; px[i + 2] = 0; px[i + 3] = 0
        } else {
            let nearOutside = [(1, 0), (-1, 0), (0, 1), (0, -1)].contains { dx, dy in
                let nx = x + dx, ny = y + dy
                return nx >= 0 && ny >= 0 && nx < w && ny < h && outside[ny * w + nx]
            }
            if nearOutside { px[i] = 0; px[i + 1] = 0; px[i + 2] = 0; px[i + 3] = 150 }
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        }
    }
}

let crop = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
let cropped = rep.cgImage!.cropping(to: crop)!
let out = NSBitmapImageRep(cgImage: cropped)
try out.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
print("Wrote \(args[2]) \(out.pixelsWide)x\(out.pixelsHigh)")
