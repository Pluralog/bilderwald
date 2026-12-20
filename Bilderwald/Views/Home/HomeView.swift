import SwiftUI

/// Start screen: a drawn forest with two big picture buttons. No text is needed to find your way.
struct HomeView: View {
    @Environment(ContentStore.self) private var content

    let onPuzzle: () -> Void
    let onMemory: () -> Void
    let onParents: () -> Void

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let portrait = h > w
            let buttonHeight = min(h * (portrait ? 0.4 : 0.6), w * (portrait ? 0.4 : 0.34))
            let buttonWidth = buttonHeight * 1.1
            let spacing = w * 0.05
            let sideSpace = (w - 2 * buttonWidth - spacing) / 2
            ZStack {
                ForestScene()

                Image("OwlOnBranch")
                    .resizable()
                    .scaledToFit()
                    .frame(width: portrait ? w * 0.38 : max(min(h * 0.45, sideSpace + 60), 80))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .offset(x: -w * 0.02, y: h * 0.04)
                    .accessibilityHidden(true)

                VStack(spacing: 0) {
                    Image("Wordmark")
                        .resizable()
                        .scaledToFit()
                        // In portrait the height is plentiful, so the width decides; otherwise the title takes over.
                        .frame(height: portrait ? w * 0.1 : h * 0.13)
                        .padding(.top, h * 0.04)
                        .accessibilityLabel(Text("Bilderwald"))
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    HStack(spacing: spacing) {
                        GameButton(label: "Puzzle", width: buttonWidth, height: buttonHeight, action: onPuzzle) {
                            PuzzleIllustration(photo: featuredPhoto(preferring: "tawny-owl"))
                        }
                        GameButton(label: "Paare finden", width: buttonWidth, height: buttonHeight, action: onMemory) {
                            MemoryIllustration(photos: featuredPhotos(preferring: ["fire-salamander", "crested-tit", "badger"]))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.bottom, h * 0.04)

                ParentsButton(action: onParents)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 8)
                    .padding(.trailing, 12)
            }
        }
    }

    private func featuredPhoto(preferring id: String) -> Photo? {
        (content.animals.first { $0.id == id } ?? content.animals.first)?.photo
    }

    /// The preferred photos, filled up with other animals if some are missing.
    private func featuredPhotos(preferring ids: [String]) -> [Photo] {
        let preferred = ids.compactMap { id in content.animals.first { $0.id == id } }
        let others = content.animals.filter { !ids.contains($0.id) }
        return (preferred + others).prefix(ids.count).map(\.photo)
    }
}

/// Small, calm button to the parents' area. Kids who tap it only reach the parental gate.
struct ParentsButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Eltern", systemImage: "lock.fill")
                .font(.rounded(15, weight: .bold))
                .foregroundStyle(Palette.fir)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Capsule().fill(Palette.paper.opacity(0.85)))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(Text("Bereich für Eltern"))
    }
}

private struct GameButton<Illustration: View>: View {
    let label: LocalizedStringKey
    let width: CGFloat
    let height: CGFloat
    let action: () -> Void
    @ViewBuilder let illustration: Illustration

    var body: some View {
        Button(action: action) {
            VStack(spacing: height * 0.04) {
                illustration
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Text(label)
                    .font(.rounded(max(18, height * 0.11)))
                    .foregroundStyle(Palette.fir)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(height * 0.07)
            .frame(width: width, height: height)
            .background(RoundedRectangle(cornerRadius: height * 0.13).fill(Palette.paper))
            .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
            .contentShape(RoundedRectangle(cornerRadius: height * 0.13))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(Text(label))
    }
}

/// A photo with one jigsaw piece lifted out.
private struct PuzzleIllustration: View {
    let photo: Photo?

    var body: some View {
        GeometryReader { geo in
            let board = fitted(CGSize(width: 1.5, height: 1), in: geo.size)
            let origin = CGPoint(x: (geo.size.width - board.width) / 2, y: (geo.size.height - board.height) / 2)
            let piece = CGSize(width: board.width / 3, height: board.height / 2)
            let margin = JigsawShape.margin(forBody: piece)
            let edges = PieceEdges(top: 0, right: 1, bottom: -1, left: -1)
            let target = CGPoint(x: origin.x + piece.width * 1.5, y: origin.y + piece.height * 0.5)
            if let photo, let image = PhotoLoader.image(for: photo, aspectRatio: 1.5, maxPixelSize: 800) {
                ZStack(alignment: .topLeading) {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: board.width, height: board.height)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .position(x: origin.x + board.width / 2, y: origin.y + board.height / 2)
                    JigsawShape(edges: edges, margin: margin)
                        .fill(Palette.fir.opacity(0.75))
                        .frame(width: piece.width + 2 * margin, height: piece.height + 2 * margin)
                        .position(target)
                    PuzzlePieceView(image: image, row: 0, column: 1, edges: edges, boardSize: board, pieceSize: piece)
                        .shadow(color: .black.opacity(0.4), radius: 6, y: 4)
                        .rotationEffect(.degrees(12))
                        .position(x: target.x + piece.width * 0.75, y: target.y + piece.height * 0.85)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Three fanned cards: two face down, one showing an animal.
private struct MemoryIllustration: View {
    /// Up to three photos, fanned out from left to right.
    let photos: [Photo]

    private static let fan: [(angle: Double, x: CGFloat, y: CGFloat)] = [(-14, -0.55, 0.06), (-2, -0.05, 0), (12, 0.5, 0.04)]

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.height * 0.82, geo.size.width * 0.5)
            ZStack {
                ForEach(Array(photos.prefix(Self.fan.count).enumerated()), id: \.offset) { index, photo in
                    let place = Self.fan[index]
                    card(photo: photo, side: side)
                        .rotationEffect(.degrees(place.angle))
                        .offset(x: side * place.x, y: side * place.y)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityHidden(true)
    }

    private func card(photo: Photo, side: CGFloat) -> some View {
        PhotoView(photo: photo, aspectRatio: 1, maxPixelSize: 500)
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: side * 0.12))
            .overlay(RoundedRectangle(cornerRadius: side * 0.12).strokeBorder(Palette.paper, lineWidth: 3))
            .shadow(color: .black.opacity(0.35), radius: 5, y: 3)
    }
}

/// Largest size with the aspect ratio of `ratio` that fits into `container`.
private func fitted(_ ratio: CGSize, in container: CGSize) -> CGSize {
    let scale = min(container.width / ratio.width, container.height / ratio.height)
    return CGSize(width: ratio.width * scale, height: ratio.height * scale)
}
