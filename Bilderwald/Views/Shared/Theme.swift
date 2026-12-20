import SwiftUI

/// Colors taken from the app icon (see Resources/Bilderwald-Icon/LIESMICH-Uebergabe.md).
enum Palette {
    static let fir = Color(hex: 0x2F4A2A)        // Tannengrün dunkel
    static let moss = Color(hex: 0x4E6B3A)       // Moosgrün, accent
    static let nightSky = Color(hex: 0x1E3236)   // Nachthimmel
    static let bark = Color(hex: 0x59402B)       // Rindenbraun
    static let owl = Color(hex: 0x8A5A3B)        // Kauzbraun
    static let moon = Color(hex: 0xE3C27A)       // Mondgelb
    static let ochre = Color(hex: 0xD9A441)      // Ocker
    static let paper = Color(hex: 0xFBFAF4)      // Papier
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

extension Font {
    /// Rounded, heavy system font: close to the Nunito ExtraBold of the word mark, no font file needed.
    static func rounded(_ size: CGFloat, weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// Buttons shrink slightly while pressed, so even the youngest see that their tap arrived.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Round icon button on a paper background, used for navigation in all games.
struct RoundIconButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    var size: CGFloat = 60
    var tint: Color = Palette.fir
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .background(Circle().fill(Palette.paper))
                .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(Text(label))
    }
}

/// The house button that always leads back to the start screen.
struct HomeButton: View {
    var size: CGFloat = 60
    let action: () -> Void

    var body: some View {
        RoundIconButton(systemImage: "house.fill", label: "Zurück zum Wald", size: size, action: action)
    }
}

/// Small grid drawing that stands for a level: puzzle pieces or memory cards.
struct GridGlyph: View {
    let columns: Int
    let rows: Int
    var gap: CGFloat = 1.5
    var color: Color = Palette.fir

    var body: some View {
        GeometryReader { geo in
            let cellWidth = max(0, (geo.size.width - gap * CGFloat(columns - 1)) / CGFloat(columns))
            let cellHeight = max(0, (geo.size.height - gap * CGFloat(rows - 1)) / CGFloat(rows))
            ForEach(0..<(columns * rows), id: \.self) { index in
                RoundedRectangle(cornerRadius: min(cellWidth, cellHeight) * 0.15)
                    .fill(color)
                    .frame(width: cellWidth, height: cellHeight)
                    .offset(
                        x: CGFloat(index % columns) * (cellWidth + gap),
                        y: CGFloat(index / columns) * (cellHeight + gap)
                    )
            }
        }
    }
}

/// Row of level buttons. Each level is shown as a picture, never as a number or text.
struct LevelPicker: View {
    let grids: [(columns: Int, rows: Int)]
    let selection: Int
    var height: CGFloat = 52
    let accessibilityName: (Int) -> Text
    let onSelect: (Int) -> Void

    var body: some View {
        HStack(spacing: height * 0.18) {
            ForEach(grids.indices, id: \.self) { index in
                let grid = grids[index]
                let selected = index == selection
                let shape = RoundedRectangle(cornerRadius: height * 0.18, style: .continuous)
                Button {
                    onSelect(index)
                } label: {
                    GridGlyph(columns: grid.columns, rows: grid.rows, gap: height * 0.04, color: Palette.fir)
                        .frame(width: height * 0.62 * 1.5, height: height * 0.62)
                        .frame(width: height * 1.4, height: height)
                        .background(shape.fill(Palette.paper))
                        .overlay(shape.strokeBorder(Palette.ochre, lineWidth: selected ? max(3, height * 0.07) : 0))
                        .opacity(selected ? 1 : 0.72)
                        .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                        .contentShape(shape)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(accessibilityName(index))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

/// Animal photo as a square or rectangular tile, loaded at display size.
struct PhotoView: View {
    let photo: Photo
    var aspectRatio: CGFloat = 1
    var maxPixelSize: CGFloat = 700

    var body: some View {
        if let image = PhotoLoader.image(for: photo, aspectRatio: aspectRatio, maxPixelSize: maxPixelSize) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(aspectRatio, contentMode: .fit)
        } else {
            Rectangle().fill(Palette.moss).aspectRatio(aspectRatio, contentMode: .fit)
        }
    }
}

/// Finds one font size for a group of labels, so names of different length look alike.
enum UniformLabel {
    struct Fit {
        let size: CGFloat
        let lines: Int
    }

    /// Prefers one line; allows two lines if one line would need a much smaller font. Words are never split.
    static func fit(_ texts: [String], width: CGFloat, maxSize: CGFloat, minSize: CGFloat = 11) -> Fit {
        let twoLines = size(for: texts, width: width, lines: 2, maxSize: maxSize, minSize: minSize) ?? minSize
        if let oneLine = size(for: texts, width: width, lines: 1, maxSize: maxSize, minSize: minSize),
           oneLine >= twoLines * 0.9 {
            return Fit(size: oneLine, lines: 1)
        }
        return Fit(size: twoLines, lines: 2)
    }

    /// Height of the given number of lines at that size, to reserve the same space under every tile.
    static func height(for fit: Fit) -> CGFloat {
        ceil(font(size: fit.size).lineHeight * CGFloat(fit.lines))
    }

    /// Largest size between `minSize` and `maxSize` at which all texts fit, or nil if none does.
    private static func size(for texts: [String], width: CGFloat, lines: Int, maxSize: CGFloat, minSize: CGFloat) -> CGFloat? {
        var size = maxSize
        while size >= minSize {
            if texts.allSatisfy({ fits($0, width: width, lines: lines, size: size) }) { return size }
            size -= 0.5
        }
        return nil
    }

    private static func fits(_ text: String, width availableWidth: CGFloat, lines: Int, size: CGFloat) -> Bool {
        let width = availableWidth - 2 // SwiftUI needs a little more room than UIKit measures
        let attributes: [NSAttributedString.Key: Any] = [.font: font(size: size)]
        let words = text.split(separator: " ")
        guard words.allSatisfy({ (String($0) as NSString).size(withAttributes: attributes).width <= width }) else { return false }
        let bounds = (text as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin],
            attributes: attributes,
            context: nil
        )
        return bounds.height <= font(size: size).lineHeight * CGFloat(lines) + 1
    }

    /// UIKit twin of `Font.rounded(_:weight: .bold)`, used for measuring.
    private static func font(size: CGFloat) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: .bold)
        let descriptor = base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor
        return UIFont(descriptor: descriptor, size: size)
    }
}

/// Animal name under a tile: same font size for all animals, centred, never shrunk on its own.
struct AnimalNameLabel: View {
    let name: String
    let fit: UniformLabel.Fit
    var color: Color = Palette.paper

    var body: some View {
        Text(name)
            .font(.rounded(fit.size, weight: .bold))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .lineLimit(fit.lines)
            .fixedSize(horizontal: false, vertical: true)
            .frame(height: UniformLabel.height(for: fit), alignment: .top)
    }
}
