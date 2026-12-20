import SwiftUI

struct PuzzleView: View {
    @Environment(GameProgress.self) private var progress
    @Environment(Narrator.self) private var narrator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let animal: Animal
    let onHome: () -> Void
    let onPickAnother: () -> Void

    @State private var game: PuzzleGame
    @State private var gameID = UUID()
    @State private var dragStart: [Int: CGPoint] = [:]
    @State private var snapCount = 0
    @State private var isSolved = false
    @State private var showCompletion = false

    init(animal: Animal, grid: (columns: Int, rows: Int), onHome: @escaping () -> Void, onPickAnother: @escaping () -> Void) {
        self.animal = animal
        self.onHome = onHome
        self.onPickAnother = onPickAnother
        _game = State(initialValue: PuzzleGame(columns: grid.columns, rows: grid.rows))
    }

    var body: some View {
        let image = PhotoLoader.image(for: animal.photo, aspectRatio: PuzzleLayout.boardAspect, maxPixelSize: 2048)
        GeometryReader { geo in
            let barHeight = min(max(geo.size.height * 0.14, 56), 76)
            VStack(spacing: 8) {
                topBar(height: barHeight)
                GeometryReader { area in
                    let layout = PuzzleLayout(size: area.size, columns: game.columns, rows: game.rows)
                    ZStack(alignment: .topLeading) {
                        if let image {
                            board(layout: layout, image: image)
                            pieces(layout: layout, image: image)
                            if isSolved {
                                Image(uiImage: image)
                                    .resizable()
                                    .frame(width: layout.board.width, height: layout.board.height)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .position(x: layout.board.midX, y: layout.board.midY)
                                    .transition(.opacity)
                                    .allowsHitTesting(false)
                            }
                        }
                    }
                    .frame(width: area.size.width, height: area.size.height)
                    .coordinateSpace(.named(Self.playArea))
                    .task(id: gameID) {
                        if game.needsScatter { game.scatter(in: layout) }
                        #if DEBUG
                        if UserDefaults.standard.bool(forKey: "demoSolve") {
                            for piece in game.pieces {
                                game.drop(piece.id, at: layout.target(row: piece.row, column: piece.column), in: layout)
                            }
                            finish()
                        } else if case let share = UserDefaults.standard.double(forKey: "demoProgress"), share > 0 {
                            // Part of the pieces already placed, for store screenshots.
                            let count = Int((Double(game.pieces.count) * share).rounded())
                            for piece in game.pieces.shuffled().prefix(count) {
                                game.drop(piece.id, at: layout.target(row: piece.row, column: piece.column), in: layout)
                            }
                        }
                        #endif
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(GameBackground())
        .overlay {
            if showCompletion { completion }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: snapCount)
        .sensoryFeedback(.success, trigger: isSolved) { _, solved in solved }
    }

    // MARK: - Parts

    private func topBar(height: CGFloat) -> some View {
        HStack(spacing: 14) {
            HomeButton(size: height, action: onHome)
            RoundIconButton(systemImage: "square.grid.2x2.fill", label: "Anderes Tier", size: height, action: onPickAnother)
            Spacer()
            LevelPicker(
                grids: GameProgress.puzzleGrids,
                selection: progress.puzzleLevel,
                height: height * 0.8,
                accessibilityName: { index in
                    let grid = GameProgress.puzzleGrids[index]
                    return Text("\(grid.columns * grid.rows) Teile")
                },
                onSelect: { index in
                    progress.setPuzzleLevel(index)
                    restart()
                }
            )
        }
        .frame(height: height)
    }

    private func board(layout: PuzzleLayout, image: UIImage) -> some View {
        let previewOpacity = progress.puzzleLevel <= 1 ? 0.35 : 0.22
        return ZStack {
            RoundedRectangle(cornerRadius: 12).fill(Palette.paper.opacity(0.92))
            Image(uiImage: image)
                .resizable()
                .frame(width: layout.board.width, height: layout.board.height)
                .opacity(previewOpacity)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .frame(width: layout.board.width + 12, height: layout.board.height + 12)
        .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
        .position(x: layout.board.midX, y: layout.board.midY)
        .accessibilityElement()
        .accessibilityLabel(Text("Puzzle: \(animal.displayName)"))
    }

    private func pieces(layout: PuzzleLayout, image: UIImage) -> some View {
        let ordered = game.pieces.sorted { ($0.isPlaced ? -1 : $0.stackOrder) < ($1.isPlaced ? -1 : $1.stackOrder) }
        return ForEach(ordered) { piece in
            let dragging = dragStart[piece.id] != nil
            PuzzlePieceView(image: image, row: piece.row, column: piece.column, edges: piece.edges,
                            boardSize: layout.board.size, pieceSize: layout.pieceSize)
                .gesture(dragGesture(for: piece, layout: layout))
                .allowsHitTesting(!piece.isPlaced && !isSolved)
                .shadow(color: .black.opacity(piece.isPlaced ? 0 : 0.35), radius: dragging ? 10 : 3, y: dragging ? 6 : 2)
                .scaleEffect(dragging ? 1.06 : 1)
                .position(piece.isPlaced ? layout.target(row: piece.row, column: piece.column) : layout.absolute(piece.position))
                .accessibilityHidden(true)
        }
    }

    /// Fixed coordinate space for dragging. Measured in the piece's own space, the translation would shrink
    /// while the piece moves along, and the piece would trail behind the finger.
    private static let playArea = "puzzlePlayArea"

    private func dragGesture(for piece: PuzzleGame.Piece, layout: PuzzleLayout) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.playArea))
            .onChanged { value in
                if dragStart[piece.id] == nil {
                    dragStart[piece.id] = layout.absolute(piece.position)
                    game.bringToFront(piece.id)
                }
                guard let start = dragStart[piece.id] else { return }
                game.move(piece.id, to: CGPoint(x: start.x + value.translation.width, y: start.y + value.translation.height), in: layout)
            }
            .onEnded { value in
                guard let start = dragStart.removeValue(forKey: piece.id) else { return }
                let end = CGPoint(x: start.x + value.translation.width, y: start.y + value.translation.height)
                var snapped = false
                withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.75)) {
                    snapped = game.drop(piece.id, at: end, in: layout)
                }
                if snapped { snapCount += 1 }
                if game.isComplete { finish() }
            }
    }

    private var completion: some View {
        let actions = [
            CompletionAction(systemImage: "square.grid.2x2.fill", label: "Anderes Tier", perform: onPickAnother),
            CompletionAction(systemImage: "house.fill", label: "Zum Wald", perform: onHome),
        ]
        return CompletionOverlay(actions: actions) {
            AnimalCard(animal: animal, aspectRatio: PuzzleLayout.boardAspect)
        }
    }

    // MARK: - Flow

    private func finish() {
        guard !isSolved else { return }
        withAnimation(.easeInOut(duration: 0.6)) { isSolved = true }
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            guard isSolved else { return }
            showCompletion = true
            narrator.play(.short, for: animal)
        }
    }

    private func restart() {
        narrator.stop()
        let grid = progress.puzzleGrid
        game = PuzzleGame(columns: grid.columns, rows: grid.rows)
        dragStart = [:]
        isSolved = false
        showCompletion = false
        gameID = UUID()
    }
}

/// Photo, name and the short sentence of an animal, shown when a game is finished.
struct AnimalCard: View {
    @Environment(Narrator.self) private var narrator
    @Environment(\.completionScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let animal: Animal
    var aspectRatio: CGFloat = 1.5

    /// Room below the photo for the credit line (up to two lines).
    private var creditHeight: CGFloat { 30 * creditScale }
    /// The credit line grows less than the rest: it is for adults and should stay unobtrusive.
    private var creditScale: CGFloat { min(scale, 1.3) }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 24 * scale) { photo.frame(maxHeight: 200 * scale + creditHeight); text.frame(maxWidth: 300 * scale) }
            VStack(spacing: 12 * scale) { photo.frame(maxHeight: 160 * scale + creditHeight); text }
        }
    }

    private var canListen: Bool { narrator.isEnabled && narrator.hasClip(.long, for: animal) }

    /// The photo with a short credit line below it; tapping it plays the longer text.
    private var photo: some View {
        PhotoView(photo: animal.photo, aspectRatio: aspectRatio, maxPixelSize: 900)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .bottomTrailing) {
                if canListen { speakerBadge }
            }
            .contentShape(RoundedRectangle(cornerRadius: 20))
            .onTapGesture { if canListen { narrator.toggle(.long, for: animal) } }
            .accessibilityElement()
            .accessibilityLabel(Text("Foto: \(animal.displayName)"))
            .accessibilityHint(canListen ? Text("Antippen, um mehr über das Tier zu hören") : Text(verbatim: ""))
            .accessibilityAddTraits(canListen ? .isButton : [])
            .padding(.bottom, creditHeight)
            .overlay(alignment: .bottomLeading) { credit }
    }

    private var speakerBadge: some View {
        let playing = narrator.isPlaying(.long, for: animal)
        return Image(systemName: playing ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
            .font(.system(size: 22 * scale, weight: .bold))
            .foregroundStyle(Palette.fir)
            .symbolEffect(.variableColor.iterative, isActive: playing && !reduceMotion)
            .frame(width: 52 * scale, height: 52 * scale)
            .background(Circle().fill(Palette.paper))
            .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
            .padding(10)
    }

    /// Photographer and license right at the photo; the full credits with links are in the parents' area.
    private var credit: some View {
        Text("Foto: \(animal.photo.author) · \(animal.photo.license)")
            .font(.system(size: 11 * creditScale, weight: .medium, design: .rounded))
            .foregroundStyle(Palette.bark.opacity(0.65))
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .frame(height: creditHeight - 4, alignment: .topLeading)
            .padding(.horizontal, 4)
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(animal.displayName)
                .font(.rounded(40 * scale))
                .foregroundStyle(Palette.fir)
                .minimumScaleFactor(0.7)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(animal.sentence.text)
                .font(.rounded(20 * scale, weight: .semibold))
                .foregroundStyle(Palette.bark)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Plain dark-green background for the games, so the photos stand out.
struct GameBackground: View {
    var body: some View {
        RadialGradient(colors: [Palette.moss, Palette.fir, Color(hex: 0x223820)],
                       center: .center, startRadius: 40, endRadius: 900)
            .ignoresSafeArea()
    }
}
