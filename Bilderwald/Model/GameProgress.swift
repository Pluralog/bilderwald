import Foundation

/// Difficulty levels of both games, stored on the device only. Children or parents pick them; the app never pushes.
@Observable
final class GameProgress {
    /// Puzzle grids as (columns, rows): 4, 8, 12 and 24 pieces.
    static let puzzleGrids: [(columns: Int, rows: Int)] = [(2, 2), (4, 2), (4, 3), (6, 4)]
    /// Number of cards in the memory game.
    static let memoryCardCounts = [4, 6, 8, 12]

    private let defaults: UserDefaults

    var puzzleLevel: Int { didSet { save() } }
    var memoryLevel: Int { didSet { save() } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        puzzleLevel = defaults.integer(forKey: Keys.puzzleLevel)
        memoryLevel = defaults.integer(forKey: Keys.memoryLevel)
    }

    var puzzleGrid: (columns: Int, rows: Int) { Self.puzzleGrids[puzzleLevel.clamped(to: 0...Self.puzzleGrids.count - 1)] }
    var memoryCardCount: Int { Self.memoryCardCounts[memoryLevel.clamped(to: 0...Self.memoryCardCounts.count - 1)] }

    func setPuzzleLevel(_ level: Int) {
        guard level != puzzleLevel else { return }
        puzzleLevel = level
    }

    func setMemoryLevel(_ level: Int) {
        guard level != memoryLevel else { return }
        memoryLevel = level
    }

    private func save() {
        defaults.set(puzzleLevel, forKey: Keys.puzzleLevel)
        defaults.set(memoryLevel, forKey: Keys.memoryLevel)
    }

    private enum Keys {
        static let puzzleLevel = "puzzleLevel"
        static let memoryLevel = "memoryLevel"
    }
}

extension Comparable {
    nonisolated func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
