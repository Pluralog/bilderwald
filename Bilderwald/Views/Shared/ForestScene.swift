import SwiftUI

/// Calm, flat forest landscape drawn in code, in the style of the app icon. `night` adds stars and darkens it.
struct ForestScene: View {
    var night = false

    var body: some View {
        Canvas { context, size in
            drawSky(in: &context, size: size)
            drawMoon(in: &context, size: size)
            if night { drawStars(in: &context, size: size) }
            var random = SeededRandom(seed: 7)
            for layer in Self.layers(night: night) {
                drawTreeLayer(layer, in: &context, size: size, random: &random)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private struct TreeLayer {
        let baseline: CGFloat      // fraction of the height
        let treeHeight: ClosedRange<CGFloat>
        let spacing: CGFloat       // fraction of the height
        let color: Color
    }

    private static func layers(night: Bool) -> [TreeLayer] {
        let colors: [UInt32] = night ? [0x1F3330, 0x1A2C24, 0x15241B] : [0x3C5A4A, 0x30503A, 0x253E28]
        return [
            TreeLayer(baseline: 0.66, treeHeight: 0.22...0.34, spacing: 0.10, color: Color(hex: colors[0])),
            TreeLayer(baseline: 0.78, treeHeight: 0.26...0.40, spacing: 0.15, color: Color(hex: colors[1])),
            TreeLayer(baseline: 0.92, treeHeight: 0.30...0.50, spacing: 0.24, color: Color(hex: colors[2])),
        ]
    }

    private func drawSky(in context: inout GraphicsContext, size: CGSize) {
        let colors = night
            ? [Color(hex: 0x0E1A1E), Palette.nightSky]
            : [Palette.nightSky, Color(hex: 0x4A6A5A)]
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.75))
        )
    }

    private func drawMoon(in context: inout GraphicsContext, size: CGSize) {
        let radius = min(size.width, size.height) * 0.07
        let center = CGPoint(x: size.width * 0.74, y: size.height * 0.22)
        let halo = CGRect(x: center.x - radius * 1.7, y: center.y - radius * 1.7, width: radius * 3.4, height: radius * 3.4)
        context.fill(Path(ellipseIn: halo), with: .color(Palette.moon.opacity(0.12)))
        let disc = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: disc), with: .color(Palette.moon))
    }

    private func drawStars(in context: inout GraphicsContext, size: CGSize) {
        var random = SeededRandom(seed: 3)
        for _ in 0..<45 {
            let x = random.next() * size.width
            let y = random.next() * size.height * 0.55
            let r = 0.8 + random.next() * 1.6
            context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)),
                         with: .color(Palette.paper.opacity(0.5 + random.next() * 0.4)))
        }
    }

    private func drawTreeLayer(_ layer: TreeLayer, in context: inout GraphicsContext, size: CGSize, random: inout SeededRandom) {
        let baseY = size.height * layer.baseline
        // Gentle hill under the trees
        var hill = Path()
        hill.move(to: CGPoint(x: 0, y: baseY))
        hill.addCurve(to: CGPoint(x: size.width, y: baseY + size.height * 0.02),
                      control1: CGPoint(x: size.width * 0.3, y: baseY - size.height * 0.04),
                      control2: CGPoint(x: size.width * 0.7, y: baseY + size.height * 0.05))
        hill.addLine(to: CGPoint(x: size.width, y: size.height))
        hill.addLine(to: CGPoint(x: 0, y: size.height))
        hill.closeSubpath()
        context.fill(hill, with: .color(layer.color))

        var x = -size.height * layer.spacing * random.next()
        while x < size.width + size.height * 0.1 {
            let height = size.height * (layer.treeHeight.lowerBound + random.next() * (layer.treeHeight.upperBound - layer.treeHeight.lowerBound))
            let base = CGPoint(x: x, y: baseY + size.height * 0.03)
            if random.next() < 0.6 {
                context.fill(firTree(base: base, height: height), with: .color(layer.color))
            } else {
                context.fill(roundTree(base: base, height: height), with: .color(layer.color))
            }
            x += size.height * layer.spacing * (0.7 + random.next() * 0.6)
        }
    }

    private func firTree(base: CGPoint, height: CGFloat) -> Path {
        var path = Path()
        let width = height * 0.5
        for tier in 0..<3 {
            let t = CGFloat(tier)
            let bottom = base.y - height * 0.08 - t * height * 0.26
            let tierWidth = width * (1 - t * 0.25)
            let top = bottom - height * 0.42
            path.move(to: CGPoint(x: base.x - tierWidth / 2, y: bottom))
            path.addLine(to: CGPoint(x: base.x, y: top))
            path.addLine(to: CGPoint(x: base.x + tierWidth / 2, y: bottom))
            path.closeSubpath()
        }
        path.addRect(CGRect(x: base.x - height * 0.03, y: base.y - height * 0.1, width: height * 0.06, height: height * 0.1))
        return path
    }

    private func roundTree(base: CGPoint, height: CGFloat) -> Path {
        var path = Path()
        let crown = height * 0.62
        path.addEllipse(in: CGRect(x: base.x - crown * 0.45, y: base.y - height, width: crown * 0.9, height: crown))
        path.addEllipse(in: CGRect(x: base.x - crown * 0.62, y: base.y - height * 0.72, width: crown * 0.7, height: crown * 0.6))
        path.addEllipse(in: CGRect(x: base.x - crown * 0.08, y: base.y - height * 0.7, width: crown * 0.7, height: crown * 0.6))
        path.addRect(CGRect(x: base.x - height * 0.035, y: base.y - height * 0.42, width: height * 0.07, height: height * 0.42))
        return path
    }
}

/// Small deterministic random generator, so the drawn forest looks the same on every launch.
struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }

    /// Next value in 0..<1.
    mutating func next() -> CGFloat {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return CGFloat(state >> 11) / CGFloat(1 << 53)
    }
}
