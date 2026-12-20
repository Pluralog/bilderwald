import SwiftUI

/// Parental gate as required for the Kids category: a multiplication task written out in words,
/// which pre-school children cannot read.
struct ParentalGate: View {
    let onSuccess: () -> Void
    let onCancel: () -> Void

    @State private var task = GateTask.random()
    @State private var input = ""
    @State private var shakes = 0

    var body: some View {
        GeometryReader { geo in
            let key = min(64, (geo.size.height - 40) / 4 - 10)
            ZStack(alignment: .topLeading) {
                Palette.paper.ignoresSafeArea()
                ViewThatFits {
                    HStack(spacing: 40) { prompt; keypad(keySize: key) }
                    VStack(spacing: 24) { prompt; keypad(keySize: key) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()

                Button(action: onCancel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Palette.fir)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Palette.fir.opacity(0.1)))
                }
                .accessibilityLabel(Text("Schließen"))
                .padding(16)
            }
        }
    }

    private var prompt: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Dieser Bereich ist für Erwachsene.")
                .font(.title2.bold())
                .foregroundStyle(Palette.fir)
            Text("Bitte tippe das Ergebnis ein:")
                .foregroundStyle(Palette.bark)
            Text(task.question)
                .font(.title.bold())
                .foregroundStyle(Palette.fir)
            HStack(spacing: 10) {
                ForEach(0..<task.answerDigits, id: \.self) { index in
                    let digit = index < input.count ? String(Array(input)[index]) : ""
                    Text(digit)
                        .font(.title.monospacedDigit().bold())
                        .frame(width: 48, height: 56)
                        .background(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.moss, lineWidth: 2))
                }
            }
            .modifier(Shake(amount: CGFloat(shakes)))
            .accessibilityElement()
            .accessibilityLabel(Text("Eingabe: \(input)"))
        }
        .frame(maxWidth: 360, alignment: .leading)
    }

    private func keypad(keySize: CGFloat) -> some View {
        let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "⌫"]
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(keySize), spacing: 12), count: 3), spacing: 10) {
            ForEach(keys, id: \.self) { key in
                if key.isEmpty {
                    Color.clear.frame(width: keySize, height: keySize)
                } else {
                    Button { press(key) } label: {
                        Group {
                            if key == "⌫" {
                                Image(systemName: "delete.left")
                            } else {
                                Text(key)
                            }
                        }
                        .font(.title2.bold())
                        .foregroundStyle(Palette.fir)
                        .frame(width: keySize, height: keySize)
                        .background(Circle().fill(Palette.moss.opacity(0.15)))
                    }
                    .accessibilityLabel(key == "⌫" ? Text("Löschen") : Text(verbatim: key))
                }
            }
        }
        .frame(width: keySize * 3 + 24)
    }

    private func press(_ key: String) {
        if key == "⌫" {
            if !input.isEmpty { input.removeLast() }
            return
        }
        input.append(key)
        guard input.count >= task.answerDigits else { return }
        if Int(input) == task.answer {
            onSuccess()
        } else {
            withAnimation(.default) { shakes += 1 }
            input = ""
            task = GateTask.random()
        }
    }
}

struct GateTask {
    let a: Int
    let b: Int

    var answer: Int { a * b }
    var answerDigits: Int { String(answer).count }

    var question: LocalizedStringKey {
        "\(Self.spelledOut(a)) mal \(Self.spelledOut(b))"
    }

    static func random() -> GateTask {
        GateTask(a: Int.random(in: 4...9), b: Int.random(in: 4...9))
    }

    /// Number written as a word in the app language, e.g. "sieben".
    private static func spelledOut(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .spellOut
        formatter.locale = AppLanguage.shared.locale
        return formatter.string(from: NSNumber(value: number)) ?? String(number)
    }
}

private struct Shake: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(amount * .pi * 4), y: 0))
    }
}
