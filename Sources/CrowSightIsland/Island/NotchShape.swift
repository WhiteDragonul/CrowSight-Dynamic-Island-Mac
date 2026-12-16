import SwiftUI

/// The island outline: flush with the top of the screen, with small concave "ears" at the top
/// corners so it melts into the bezel, and continuous (squircle-like) bottom corners.
struct NotchShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set {
            topRadius = newValue.first
            bottomRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let t = min(topRadius, rect.width / 4)
        let b = min(bottomRadius, (rect.height - t), (rect.width - 2 * t) / 2)
        // Control point factor for a smooth, continuous-looking curve.
        let k: CGFloat = 0.38

        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))

        // Top-left ear (concave).
        p.addCurve(
            to: CGPoint(x: rect.minX + t, y: rect.minY + t),
            control1: CGPoint(x: rect.minX + t * 0.62, y: rect.minY),
            control2: CGPoint(x: rect.minX + t, y: rect.minY + t * 0.38)
        )
        p.addLine(to: CGPoint(x: rect.minX + t, y: rect.maxY - b))

        // Bottom-left corner.
        p.addCurve(
            to: CGPoint(x: rect.minX + t + b, y: rect.maxY),
            control1: CGPoint(x: rect.minX + t, y: rect.maxY - b * k),
            control2: CGPoint(x: rect.minX + t + b * k, y: rect.maxY)
        )
        p.addLine(to: CGPoint(x: rect.maxX - t - b, y: rect.maxY))

        // Bottom-right corner.
        p.addCurve(
            to: CGPoint(x: rect.maxX - t, y: rect.maxY - b),
            control1: CGPoint(x: rect.maxX - t - b * k, y: rect.maxY),
            control2: CGPoint(x: rect.maxX - t, y: rect.maxY - b * k)
        )
        p.addLine(to: CGPoint(x: rect.maxX - t, y: rect.minY + t))

        // Top-right ear (concave).
        p.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control1: CGPoint(x: rect.maxX - t, y: rect.minY + t * 0.38),
            control2: CGPoint(x: rect.maxX - t * 0.62, y: rect.minY)
        )
        p.closeSubpath()
        return p
    }
}
