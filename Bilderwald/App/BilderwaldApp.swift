import SwiftUI

@main
struct BilderwaldApp: App {
    @State private var content = ContentStore()
    @State private var progress = GameProgress()
    @State private var playTime = PlayTimeLimit()
    @State private var narrator = Narrator()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(content)
                .environment(progress)
                .environment(playTime)
                .environment(narrator)
                .preferredColorScheme(.light)
                // A language chosen in the parents' area applies at once, without restarting the app.
                .environment(\.locale, AppLanguage.shared.locale)
        }
    }
}
