import SwiftUI

/// Top-level navigation. A plain state switch instead of a navigation stack: no back swipes, no system bars.
struct RootView: View {
    enum Screen: Equatable {
        case home
        case puzzlePicker
        case puzzle(Animal)
        case memory
    }

    @Environment(ContentStore.self) private var content
    @Environment(GameProgress.self) private var progress
    @Environment(PlayTimeLimit.self) private var playTime
    @Environment(Narrator.self) private var narrator
    @Environment(\.scenePhase) private var scenePhase

    @State private var screen: Screen = .home
    @State private var showParents = false

    var body: some View {
        ZStack {
            switch screen {
            case .home:
                HomeView(
                    onPuzzle: { go(.puzzlePicker) },
                    onMemory: { go(.memory) },
                    onParents: { showParents = true }
                )
            case .puzzlePicker:
                PuzzlePickerView(onHome: { go(.home) }, onPick: { go(.puzzle($0)) })
            case .puzzle(let animal):
                PuzzleView(animal: animal, grid: progress.puzzleGrid,
                           onHome: { go(.home) }, onPickAnother: { go(.puzzlePicker) })
                    .id(animal.id)
            case .memory:
                MemoryView(onHome: { go(.home) })
            }

            if playTime.isExpired {
                BedtimeView(onParents: { showParents = true })
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.8), value: playTime.isExpired)
        // The narrator never talks across screens, into the night scene or the parents' area.
        .onChange(of: screen) { narrator.stop() }
        .onChange(of: playTime.isExpired) { if playTime.isExpired { narrator.stop() } }
        .onChange(of: showParents) { if showParents { narrator.stop() } }
        .onChange(of: scenePhase) { if scenePhase != .active { narrator.stop() } }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .fullScreenCover(isPresented: $showParents) {
            ParentsArea(onClose: { showParents = false })
                .environment(\.locale, AppLanguage.shared.locale)
        }
        #if DEBUG
        .onAppear(perform: applyDemoArguments)
        #endif
        .task(id: scenePhase) {
            // Count play time only while the app is visible and the parents' area is closed.
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if !showParents && !playTime.isExpired { playTime.tick() }
            }
        }
    }

    #if DEBUG
    /// Launch arguments for screenshots in the simulator, e.g. `-demoScreen puzzle -demoAnimal badger`.
    /// Screens: picker, puzzle, memory, parents, bedtime. `-demoUnlocked YES` skips the parental gate,
    /// `-demoSolve YES` solves a game at once.
    private func applyDemoArguments() {
        let defaults = UserDefaults.standard
        let animal = content.animals.first { $0.id == defaults.string(forKey: "demoAnimal") } ?? content.animals.first
        switch defaults.string(forKey: "demoScreen") {
        case "picker": screen = .puzzlePicker
        case "puzzle": if let animal { screen = .puzzle(animal) }
        case "memory": screen = .memory
        case "parents": showParents = true
        case "bedtime": playTime.tick(seconds: playTime.limitMinutes * 60)
        default: break
        }
    }
    #endif

    private func go(_ next: Screen) {
        withAnimation(.easeInOut(duration: 0.3)) { screen = next }
    }
}

/// Shown when the daily play time is over: the forest turns to night and the animals go to sleep.
struct BedtimeView: View {
    @Environment(Narrator.self) private var narrator

    let onParents: () -> Void

    private func message(separator: Text) -> some View {
        (Text("Deine tägliche Spielzeit ist jetzt vorbei.") + separator
            + Text("Die Tiere schlafen jetzt.\nNur der Waldkauz ist noch wach."))
            .fixedSize()
    }

    var body: some View {
        GeometryReader { geo in
            let scale = CompletionScale.of(geo.size)
            ZStack {
                ForestScene(night: true)
                VStack(spacing: geo.size.height * 0.03) {
                    Image("OwlOnBranch")
                        .resizable()
                        .scaledToFit()
                        .frame(height: geo.size.height * 0.45)
                        .accessibilityHidden(true)
                    Text("Gute Nacht, Wald!")
                        .font(.rounded(min(48 * scale, geo.size.height * 0.1)))
                        .foregroundStyle(Palette.paper)
                    // Two lines if they fit, otherwise also a break after the first sentence, never mid-sentence.
                    ViewThatFits(in: .horizontal) {
                        message(separator: Text(verbatim: " "))
                        message(separator: Text(verbatim: "\n"))
                    }
                    .font(.rounded(min(22 * scale, geo.size.height * 0.05), weight: .semibold))
                    .foregroundStyle(Palette.moon)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: geo.size.width * 0.9)
                }
                .padding()
                ParentsButton(action: onParents)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 8)
                    .padding(.trailing, 12)
            }
        }
        .task {
            // Let the night fall first, then say good night once.
            try? await Task.sleep(for: .seconds(1.2))
            narrator.playBedtime()
        }
    }
}
