import SwiftUI

/// The child picks the animal for the next puzzle.
struct PuzzlePickerView: View {
    @Environment(ContentStore.self) private var content
    @Environment(GameProgress.self) private var progress

    let onHome: () -> Void
    let onPick: (Animal) -> Void

    var body: some View {
        GeometryReader { geo in
            let barHeight = min(max(geo.size.height * 0.14, 56), 76)
            let columns = content.animals.count > 6 ? 4 : 3
            let spacing = min(geo.size.width, geo.size.height) * 0.035
            let rows = CGFloat((content.animals.count + columns - 1) / columns)
            let availableHeight = geo.size.height - barHeight - 40
            // Tiles fit two rows on screen; more animals scroll.
            let tileWidth = (geo.size.width - 24 - spacing * CGFloat(columns - 1)) / CGFloat(columns)
            let rowHeight = (availableHeight - spacing * (min(rows, 2) - 1)) / min(rows, 2)
            let (tile, labelFit) = Self.tileAndLabel(names: content.animals.map(\.displayName),
                                                     tileWidth: tileWidth, rowHeight: rowHeight)
            VStack(spacing: 12) {
                HStack(spacing: 14) {
                    HomeButton(size: barHeight, action: onHome)
                    Spacer()
                    LevelPicker(
                        grids: GameProgress.puzzleGrids,
                        selection: progress.puzzleLevel,
                        height: barHeight * 0.8,
                        accessibilityName: { index in
                            let grid = GameProgress.puzzleGrids[index]
                            return Text("\(grid.columns * grid.rows) Teile")
                        },
                        onSelect: progress.setPuzzleLevel
                    )
                }
                .frame(height: barHeight)

                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(tile), spacing: spacing), count: columns), spacing: spacing) {
                        ForEach(content.animals) { animal in
                            Button { onPick(animal) } label: {
                                VStack(spacing: 4) {
                                    PhotoView(photo: animal.photo, aspectRatio: 1, maxPixelSize: 600)
                                        .frame(width: tile, height: tile)
                                        .clipShape(RoundedRectangle(cornerRadius: tile * 0.12))
                                        .overlay(RoundedRectangle(cornerRadius: tile * 0.12).strokeBorder(Palette.paper, lineWidth: 4))
                                        .shadow(color: .black.opacity(0.3), radius: 5, y: 3)
                                    AnimalNameLabel(name: animal.displayName, fit: labelFit)
                                        .frame(width: tile + 6)
                                }
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityLabel(Text(animal.displayName))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(GameBackground())
    }

    /// Tile size and name font depend on each other: bigger names leave less room for the photo.
    /// A few rounds settle both; the font is measured last against the final tile width.
    private static func tileAndLabel(names: [String], tileWidth: CGFloat, rowHeight: CGFloat) -> (CGFloat, UniformLabel.Fit) {
        var labelHeight: CGFloat = 26
        var tile = tileWidth
        for _ in 0..<3 {
            tile = min(tileWidth, rowHeight - labelHeight - 4)
            labelHeight = UniformLabel.height(for: UniformLabel.fit(names, width: tile + 6, maxSize: 20, minSize: 12))
        }
        // Never negative: the first layout pass can report a zero-sized area.
        tile = max(0, min(tileWidth, rowHeight - labelHeight - 4))
        return (tile, UniformLabel.fit(names, width: tile + 6, maxSize: 20, minSize: 12))
    }
}
