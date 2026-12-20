import Foundation

/// Rules of the memory game: find pairs of identical photos. No move counter, no time limit.
@Observable
final class MemoryGame {
    struct Card: Identifiable {
        let id: Int
        let animal: Animal
        var isFaceUp = false
        var isMatched = false
    }

    enum TapResult {
        case ignored
        case flipped
        case matched(Animal)
        case mismatched([Int])
    }

    private(set) var cards: [Card]
    /// Two open cards that do not match. They close on the next tap or after a short pause.
    private(set) var openMismatch: [Int] = []

    init(animals: [Animal], cardCount: Int) {
        let pairs = Array(animals.shuffled().prefix(cardCount / 2))
        cards = (pairs + pairs).shuffled().enumerated().map { Card(id: $0.offset, animal: $0.element) }
    }

    var isComplete: Bool { !cards.isEmpty && cards.allSatisfy(\.isMatched) }
    var foundAnimals: [Animal] {
        var seen = Set<String>()
        return cards.filter(\.isMatched).map(\.animal).filter { seen.insert($0.id).inserted }
    }

    func tap(_ id: Int) -> TapResult {
        guard let index = cards.firstIndex(where: { $0.id == id }),
              !cards[index].isFaceUp, !cards[index].isMatched else { return .ignored }

        if !openMismatch.isEmpty { closeMismatch() }
        cards[index].isFaceUp = true

        let open = cards.indices.filter { cards[$0].isFaceUp && !cards[$0].isMatched }
        guard open.count == 2 else { return .flipped }
        if cards[open[0]].animal.id == cards[open[1]].animal.id {
            cards[open[0]].isMatched = true
            cards[open[1]].isMatched = true
            return .matched(cards[open[0]].animal)
        }
        openMismatch = open.map { cards[$0].id }
        return .mismatched(openMismatch)
    }

    /// Closes the mismatched pair if it is still the same one that was opened.
    func closeMismatch(ifStill ids: [Int]? = nil) {
        if let ids, ids != openMismatch { return }
        for id in openMismatch {
            if let index = cards.firstIndex(where: { $0.id == id }) { cards[index].isFaceUp = false }
        }
        openMismatch = []
    }
}
