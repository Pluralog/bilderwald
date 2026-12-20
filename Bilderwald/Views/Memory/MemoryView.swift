import SwiftUI

struct MemoryView: View {
    @Environment(ContentStore.self) private var content
    @Environment(GameProgress.self) private var progress
    @Environment(Narrator.self) private var narrator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let onHome: () -> Void

    @State private var game: MemoryGame?
    @State private var lastMatch: Animal?
    @State private var matchCount = 0
    @State private var showCompletion = false
    @State private var screenSize: CGSize = .zero

    /// How long two different cards stay open, so children can remember them.
    private let mismatchPause: Duration = .seconds(1.8)

    var body: some View {
        GeometryReader { geo in
            let barHeight = min(max(geo.size.height * 0.14, 56), 76)
            VStack(spacing: 10) {
                topBar(height: barHeight)
                GeometryReader { area in
                    if let game {
                        grid(game: game, size: area.size)
                            .frame(width: area.size.width, height: area.size.height)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(GameBackground())
        .overlay(alignment: .bottom) {
            if let lastMatch, !showCompletion {
                Text(lastMatch.displayName)
                    .font(.rounded(34))
                    .foregroundStyle(Palette.fir)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(Palette.paper))
                    .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
                    .padding(.bottom, 16)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .id(lastMatch.id)
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            if showCompletion, let game { completion(game: game) }
        }
        .sensoryFeedback(.success, trigger: matchCount)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { screenSize = $0 }
        .onAppear {
            if game == nil { newGame() }
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "demoSolve"), let game {
                for card in game.cards { tap(card.id); if let twin = game.cards.first(where: { $0.animal.id == card.animal.id && $0.id != card.id }) { tap(twin.id) } }
            } else if case let share = UserDefaults.standard.double(forKey: "demoProgress"), share > 0, let game {
                // Some pairs already found and one card turned over, for store screenshots.
                let pairs = Int((Double(game.cards.count / 2) * share).rounded())
                for animal in game.cards.map(\.animal.id).uniqued().prefix(pairs) {
                    for card in game.cards where card.animal.id == animal { tap(card.id) }
                }
                if let open = game.cards.first(where: { !$0.isMatched }) { tap(open.id) }
            }
            #endif
        }
    }

    // MARK: - Parts

    private func topBar(height: CGFloat) -> some View {
        HStack(spacing: 14) {
            HomeButton(size: height, action: onHome)
            Spacer()
            LevelPicker(
                grids: GameProgress.memoryCardCounts.map(Self.cardGrid),
                selection: progress.memoryLevel,
                height: height * 0.8,
                accessibilityName: { index in Text("\(GameProgress.memoryCardCounts[index]) Karten") },
                onSelect: { index in
                    progress.setMemoryLevel(index)
                    newGame()
                }
            )
        }
        .frame(height: height)
    }

    private func grid(game: MemoryGame, size: CGSize) -> some View {
        let count = game.cards.count
        let spacing = min(size.width, size.height) * 0.04
        let (columns, side) = Self.bestGrid(count: count, in: size, spacing: spacing)
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(side), spacing: spacing), count: columns), spacing: spacing) {
            ForEach(game.cards) { card in
                MemoryCardView(card: card, side: side)
                    .onTapGesture { tap(card.id) }
                    .accessibilityElement()
                    .accessibilityLabel(card.isFaceUp || card.isMatched ? Text(card.animal.displayName) : Text("Verdeckte Karte"))
                    .accessibilityAddTraits(.isButton)
            }
        }
    }

    private func completion(game: MemoryGame) -> some View {
        let actions = [
            CompletionAction(systemImage: "arrow.counterclockwise", label: "Noch einmal") { newGame() },
            CompletionAction(systemImage: "house.fill", label: "Zum Wald", perform: onHome),
        ]
        let animals = game.foundAnimals
        let spacing = 14 * CompletionScale.of(screenSize)
        let count = CGFloat(max(animals.count, 1))
        // Card is at most 90 % of the screen, minus its padding
        let available = screenSize.width * 0.9 - min(screenSize.width, screenSize.height) * 0.1
        let scale = CompletionScale.of(screenSize)
        let thumb = max(56, min(120 * scale, (available - spacing * (count - 1)) / count))
        let labelFit = UniformLabel.fit(animals.map(\.displayName), width: thumb + spacing * 0.8, maxSize: 17 * scale, minSize: 11)
        let rowWidth = thumb * count + spacing * (count - 1)
        return CompletionOverlay(actions: actions) {
            VStack(spacing: 12) {
                HStack(alignment: .top, spacing: spacing) {
                    ForEach(animals) { animal in
                        VStack(spacing: 6) {
                            PhotoView(photo: animal.photo, aspectRatio: 1, maxPixelSize: 400)
                                .frame(width: thumb, height: thumb)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            AnimalNameLabel(name: animal.displayName, fit: labelFit, color: Palette.fir)
                                .frame(width: thumb + spacing * 0.8)
                        }
                        .frame(width: thumb)
                        .contentShape(Rectangle())
                        .onTapGesture { narrator.play(.name, for: animal) }
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                    }
                }
                Self.credits(for: animals, scale: min(scale, 1.3))
                    .frame(width: max(rowWidth, 200))
            }
        }
    }

    // MARK: - Flow

    private func tap(_ id: Int) {
        guard let game else { return }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.8)) {
            switch game.tap(id) {
            case .matched(let animal):
                lastMatch = animal
                matchCount += 1
                narrator.play(.name, for: animal)
                hideMatchBanner(for: animal)
                if game.isComplete { finish() }
            case .mismatched(let ids):
                Task {
                    try? await Task.sleep(for: mismatchPause)
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { game.closeMismatch(ifStill: ids) }
                }
            case .flipped, .ignored:
                break
            }
        }
    }

    private func hideMatchBanner(for animal: Animal) {
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            if lastMatch?.id == animal.id { withAnimation { lastMatch = nil } }
        }
    }

    private func finish() {
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            showCompletion = true
        }
    }

    private func newGame() {
        narrator.stop()
        game = MemoryGame(animals: content.animals, cardCount: min(progress.memoryCardCount, content.animals.count * 2))
        lastMatch = nil
        showCompletion = false
    }

    /// Photographers and licenses of the photos shown; the full credits with links are in the parents' area.
    private static func credits(for animals: [Animal], scale: CGFloat) -> some View {
        var seen = Set<String>()
        let names = animals
            .map { "\($0.photo.author) (\($0.photo.license))" }
            .filter { seen.insert($0).inserted }
            .joined(separator: " · ")
        return Text("Fotos: \(names)")
            .font(.system(size: 11 * scale, weight: .medium, design: .rounded))
            .foregroundStyle(Palette.bark.opacity(0.65))
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .minimumScaleFactor(0.8)
    }

    // MARK: - Layout helpers

    /// Picture of a level in the level picker.
    static func cardGrid(_ count: Int) -> (columns: Int, rows: Int) {
        switch count {
        case ...4: (2, 2)
        case 5...6: (3, 2)
        case 7...8: (4, 2)
        default: (4, 3)
        }
    }

    /// Column count that gives the largest square cards for the available space.
    static func bestGrid(count: Int, in size: CGSize, spacing: CGFloat) -> (columns: Int, side: CGFloat) {
        var best = (columns: 1, side: CGFloat(0))
        for columns in 1...max(count, 1) {
            let rows = (count + columns - 1) / columns
            let side = min(
                (size.width - spacing * CGFloat(columns - 1)) / CGFloat(columns),
                (size.height - spacing * CGFloat(rows - 1)) / CGFloat(rows)
            )
            if side > best.side { best = (columns, side) }
        }
        return (best.columns, max(best.side, 20))
    }
}

/// A card that turns over in 3D; with "Reduce Motion" it simply cross-fades.
struct MemoryCardView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let card: MemoryGame.Card
    let side: CGFloat

    var body: some View {
        let faceUp = card.isFaceUp || card.isMatched
        let radius = side * 0.12
        ZStack {
            back(radius: radius).opacity(faceUp ? 0 : 1)
            front(radius: radius)
                .opacity(faceUp ? 1 : 0)
                .rotation3DEffect(.degrees(reduceMotion ? 0 : 180), axis: (0, 1, 0))
        }
        .frame(width: side, height: side)
        .rotation3DEffect(.degrees(faceUp && !reduceMotion ? 180 : 0), axis: (0, 1, 0), perspective: 0.4)
        .shadow(color: .black.opacity(0.3), radius: 5, y: 3)
        .contentShape(RoundedRectangle(cornerRadius: radius))
    }

    private func front(radius: CGFloat) -> some View {
        PhotoView(photo: card.animal.photo, aspectRatio: 1, maxPixelSize: 600)
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius)
                .strokeBorder(card.isMatched ? Palette.ochre : Palette.paper, lineWidth: max(3, side * 0.03)))
    }

    private func back(radius: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius).fill(Palette.moss)
            RoundedRectangle(cornerRadius: radius * 0.7)
                .strokeBorder(Palette.paper.opacity(0.6), lineWidth: max(2, side * 0.02))
                .padding(side * 0.07)
            Image(systemName: "leaf.fill")
                .font(.system(size: side * 0.36))
                .foregroundStyle(Palette.paper.opacity(0.85))
                .rotationEffect(.degrees(-20))
        }
        .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Palette.paper, lineWidth: max(3, side * 0.03)))
    }
}

#if DEBUG
private extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
#endif
