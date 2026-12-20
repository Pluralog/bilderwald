import SwiftUI

/// Calm closing card after a game: no points, no stars, just the animals and a few big choices.
struct CompletionOverlay<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    let content: Content
    let actions: [CompletionAction]

    init(actions: [CompletionAction], @ViewBuilder content: () -> Content) {
        self.actions = actions
        self.content = content()
    }

    var body: some View {
        GeometryReader { geo in
            let short = min(geo.size.width, geo.size.height)
            let scale = CompletionScale.of(geo.size)
            ZStack {
                Color.black.opacity(0.45).ignoresSafeArea()
                VStack(spacing: short * 0.04) {
                    content
                        .environment(\.completionScale, scale)
                    HStack(spacing: short * 0.07) {
                        ForEach(actions) { action in
                            CompletionButton(action: action, size: max(64, short * 0.15), labelSize: 15 * scale)
                        }
                    }
                }
                .padding(short * 0.05)
                .background(RoundedRectangle(cornerRadius: 32).fill(Palette.paper))
                .shadow(color: .black.opacity(0.3), radius: 20, y: 8)
                .frame(maxWidth: geo.size.width * 0.9, maxHeight: geo.size.height * 0.94)
                .scaleEffect(appeared || reduceMotion ? 1 : 0.85)
                .opacity(appeared ? 1 : 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { appeared = true }
        }
    }
}

struct CompletionAction: Identifiable {
    let id = UUID()
    let systemImage: String
    let label: LocalizedStringKey
    let perform: () -> Void
}

/// How much bigger the completion card is drawn on large screens, so it does not look lost on an iPad.
enum CompletionScale {
    static func of(_ size: CGSize) -> CGFloat {
        min(max(min(size.width, size.height) / 430, 1), 1.7)
    }
}

extension EnvironmentValues {
    @Entry var completionScale: CGFloat = 1
}

private struct CompletionButton: View {
    let action: CompletionAction
    let size: CGFloat
    let labelSize: CGFloat

    var body: some View {
        Button(action: action.perform) {
            VStack(spacing: 6) {
                Image(systemName: action.systemImage)
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(Palette.paper)
                    .frame(width: size, height: size)
                    .background(Circle().fill(Palette.fir))
                Text(action.label)
                    .font(.rounded(labelSize, weight: .bold))
                    .foregroundStyle(Palette.bark)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}
