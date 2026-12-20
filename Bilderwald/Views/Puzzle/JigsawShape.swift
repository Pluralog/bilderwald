import SwiftUI

/// Which way each side of a piece goes: a knob out (+1), a hole in (-1) or flat (0) on the border.
nonisolated struct PieceEdges: Hashable, Sendable {
    var top = 0
    var right = 0
    var bottom = 0
    var left = 0
}

/// Classic jigsaw piece. The piece body fills `rect` minus `margin` on each side; knobs reach into the margin.
nonisolated struct JigsawShape: Shape {
    let edges: PieceEdges
    let margin: CGFloat

    /// Margin needed around a body of the given size so the knobs fit.
    static func margin(forBody size: CGSize) -> CGFloat {
        min(size.width, size.height) * 0.32
    }

    func path(in rect: CGRect) -> Path {
        let body = rect.insetBy(dx: margin, dy: margin)
        let unit = min(body.width, body.height)
        let corners = [
            CGPoint(x: body.minX, y: body.minY),
            CGPoint(x: body.maxX, y: body.minY),
            CGPoint(x: body.maxX, y: body.maxY),
            CGPoint(x: body.minX, y: body.maxY),
        ]
        let signs = [edges.top, edges.right, edges.bottom, edges.left]
        var path = Path()
        path.move(to: corners[0])
        for side in 0..<4 {
            addEdge(to: &path, from: corners[side], to: corners[(side + 1) % 4], sign: signs[side], unit: unit)
        }
        path.closeSubpath()
        return path
    }

    /// Draws one side clockwise. The knob is sized by the shorter body side, so it looks the same on every piece.
    private func addEdge(to path: inout Path, from a: CGPoint, to b: CGPoint, sign: Int, unit: CGFloat) {
        guard sign != 0 else {
            path.addLine(to: b)
            return
        }
        let length = hypot(b.x - a.x, b.y - a.y)
        let direction = CGPoint(x: (b.x - a.x) / length, y: (b.y - a.y) / length)
        // Outward normal for a clockwise path in a y-down coordinate system
        let normal = CGPoint(x: direction.y, y: -direction.x)
        func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
            let along = length / 2 + u * unit
            let out = v * unit * CGFloat(sign)
            return CGPoint(x: a.x + direction.x * along + normal.x * out,
                           y: a.y + direction.y * along + normal.y * out)
        }
        path.addLine(to: point(-0.15, 0))
        path.addCurve(to: point(0, 0.3), control1: point(-0.24, 0.2), control2: point(-0.14, 0.3))
        path.addCurve(to: point(0.15, 0), control1: point(0.14, 0.3), control2: point(0.24, 0.2))
        path.addLine(to: b)
    }
}

/// One piece of the photo, cut out with the jigsaw shape.
struct PuzzlePieceView: View {
    let image: UIImage
    let row: Int
    let column: Int
    let edges: PieceEdges
    let boardSize: CGSize
    let pieceSize: CGSize

    var body: some View {
        let margin = JigsawShape.margin(forBody: pieceSize)
        let shape = JigsawShape(edges: edges, margin: margin)
        Image(uiImage: image)
            .resizable()
            .frame(width: boardSize.width, height: boardSize.height)
            .offset(x: -CGFloat(column) * pieceSize.width + margin,
                    y: -CGFloat(row) * pieceSize.height + margin)
            .frame(width: pieceSize.width + 2 * margin, height: pieceSize.height + 2 * margin, alignment: .topLeading)
            .clipShape(shape)
            .overlay(shape.stroke(Palette.paper.opacity(0.7), lineWidth: 1.5))
            .contentShape(shape)
    }
}
