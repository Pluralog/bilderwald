import SwiftUI

/// State of one puzzle. Piece positions are stored relative to the play area (0…1), so they survive resizing.
@Observable
final class PuzzleGame {
    struct Piece: Identifiable {
        let id: Int
        let row: Int
        let column: Int
        let edges: PieceEdges
        var position: CGPoint
        var isPlaced = false
        var stackOrder = 0
    }

    let columns: Int
    let rows: Int
    private(set) var pieces: [Piece] = []
    private var nextStackOrder = 1

    init(columns: Int, rows: Int) {
        self.columns = columns
        self.rows = rows
        pieces = Self.makePieces(columns: columns, rows: rows)
    }

    var isComplete: Bool { pieces.allSatisfy(\.isPlaced) }
    var placedCount: Int { pieces.count(where: \.isPlaced) }
    var needsScatter: Bool { pieces.contains { $0.position == .zero } }

    /// Spreads the pieces over the trays next to the board: one cell per piece on a loose grid,
    /// with a little jitter, so pieces overlap as little as possible.
    func scatter(in layout: PuzzleLayout) {
        let order = pieces.indices.shuffled()
        let trayCount = layout.trays.count
        for (trayIndex, tray) in layout.trays.enumerated() {
            let assigned = order.enumerated().filter { $0.offset % trayCount == trayIndex }.map(\.element)
            guard !assigned.isEmpty else { continue }
            let area = tray.insetBy(dx: min(layout.pieceSize.width * 0.55, tray.width / 2),
                                    dy: min(layout.pieceSize.height * 0.55, tray.height / 2))
            // Column count that leaves each piece the most room relative to its size
            let count = assigned.count
            let columns = (1...count).max { a, b in
                Self.fit(columns: a, count: count, area: area.size, piece: layout.pieceFrameSize)
                    < Self.fit(columns: b, count: count, area: area.size, piece: layout.pieceFrameSize)
            } ?? 1
            let rows = (count + columns - 1) / columns
            let cell = CGSize(width: area.width / CGFloat(columns), height: area.height / CGFloat(rows))
            for (slot, index) in assigned.enumerated() {
                let jitterX = CGFloat.random(in: -0.15...0.15) * cell.width
                let jitterY = CGFloat.random(in: -0.15...0.15) * cell.height
                let center = CGPoint(x: area.minX + (CGFloat(slot % columns) + 0.5) * cell.width + jitterX,
                                     y: area.minY + (CGFloat(slot / columns) + 0.5) * cell.height + jitterY)
                pieces[index].position = layout.normalized(center)
                pieces[index].isPlaced = false
            }
        }
    }

    private static func fit(columns: Int, count: Int, area: CGSize, piece: CGSize) -> CGFloat {
        let rows = (count + columns - 1) / columns
        return min(area.width / CGFloat(columns) / piece.width, area.height / CGFloat(rows) / piece.height)
    }

    func bringToFront(_ id: Int) {
        guard let index = pieces.firstIndex(where: { $0.id == id }) else { return }
        pieces[index].stackOrder = nextStackOrder
        nextStackOrder += 1
    }

    func move(_ id: Int, to point: CGPoint, in layout: PuzzleLayout) {
        guard let index = pieces.firstIndex(where: { $0.id == id }) else { return }
        pieces[index].position = layout.normalized(point)
    }

    /// Snaps the piece into place when it was dropped close to its spot. Returns true if it snapped.
    @discardableResult
    func drop(_ id: Int, at point: CGPoint, in layout: PuzzleLayout) -> Bool {
        guard let index = pieces.firstIndex(where: { $0.id == id }) else { return false }
        let target = layout.target(row: pieces[index].row, column: pieces[index].column)
        let tolerance = max(layout.pieceSize.width, layout.pieceSize.height) * 0.45
        if hypot(point.x - target.x, point.y - target.y) < tolerance {
            pieces[index].position = layout.normalized(target)
            pieces[index].isPlaced = true
            return true
        }
        // Keep the piece fully reachable inside the play area
        let half = CGSize(width: layout.pieceSize.width / 2, height: layout.pieceSize.height / 2)
        let clamped = CGPoint(
            x: point.x.clamped(to: half.width...max(half.width, layout.size.width - half.width)),
            y: point.y.clamped(to: half.height...max(half.height, layout.size.height - half.height))
        )
        pieces[index].position = layout.normalized(clamped)
        return false
    }

    private static func makePieces(columns: Int, rows: Int) -> [Piece] {
        // Random knob direction for every inner edge; neighbours share it with opposite signs.
        let horizontal = (0..<(rows - 1)).map { _ in (0..<columns).map { _ in Bool.random() ? 1 : -1 } }
        let vertical = (0..<rows).map { _ in (0..<(columns - 1)).map { _ in Bool.random() ? 1 : -1 } }
        var result: [Piece] = []
        for row in 0..<rows {
            for column in 0..<columns {
                let edges = PieceEdges(
                    top: row == 0 ? 0 : -horizontal[row - 1][column],
                    right: column == columns - 1 ? 0 : vertical[row][column],
                    bottom: row == rows - 1 ? 0 : horizontal[row][column],
                    left: column == 0 ? 0 : -vertical[row][column - 1]
                )
                result.append(Piece(id: row * columns + column, row: row, column: column, edges: edges, position: .zero))
            }
        }
        return result
    }
}

/// Where board and piece trays sit for a given play-area size.
struct PuzzleLayout {
    static let boardAspect: CGFloat = 1.5

    let size: CGSize
    let board: CGRect
    let trays: [CGRect]
    let pieceSize: CGSize
    let pieceFrameSize: CGSize

    init(size: CGSize, columns: Int, rows: Int) {
        self.size = size
        let aspect = Self.boardAspect
        let pieceCount = columns * rows
        if size.width >= size.height * 1.2 {
            // Landscape: board in the middle, pieces left and right
            let share: CGFloat = pieceCount >= 12 ? 0.5 : 0.56
            let width = min(size.width * share, size.height * 0.94 * aspect)
            let height = width / aspect
            board = CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
            trays = [
                CGRect(x: 0, y: 0, width: board.minX, height: size.height),
                CGRect(x: board.maxX, y: 0, width: size.width - board.maxX, height: size.height),
            ]
        } else {
            // Narrow windows: board on top, pieces below
            let width = min(size.width * 0.94, size.height * 0.42 * aspect)
            let height = width / aspect
            board = CGRect(x: (size.width - width) / 2, y: size.height * 0.03, width: width, height: height)
            trays = [CGRect(x: 0, y: board.maxY, width: size.width, height: size.height - board.maxY)]
        }
        pieceSize = CGSize(width: board.width / CGFloat(columns), height: board.height / CGFloat(rows))
        let margin = JigsawShape.margin(forBody: pieceSize)
        pieceFrameSize = CGSize(width: pieceSize.width + 2 * margin, height: pieceSize.height + 2 * margin)
    }

    func target(row: Int, column: Int) -> CGPoint {
        CGPoint(x: board.minX + (CGFloat(column) + 0.5) * pieceSize.width,
                y: board.minY + (CGFloat(row) + 0.5) * pieceSize.height)
    }

    func normalized(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x / max(size.width, 1), y: point.y / max(size.height, 1))
    }

    func absolute(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x * size.width, y: point.y * size.height)
    }
}
