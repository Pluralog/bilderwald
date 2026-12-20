import AVFoundation
import Observation

/// The recordings that exist for every animal, stored as `Content/Audio/<id>.<clip>.<language>.m4a`.
enum NarrationClip: String {
    /// Just the name, spoken when a pair is found.
    case name
    /// The short sentence, spoken when a puzzle is finished.
    case short
    /// The longer text, spoken when the photo on the finished card is tapped.
    case long
}

/// Plays the bundled narrator recordings. Offline only; parents can switch it off in the parents' area.
@Observable
final class Narrator: NSObject {
    /// Recording name without language and extension, e.g. `lynx.short` or `bedtime`.
    typealias Recording = String

    private static let enabledKey = "narratorEnabled"

    var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey)
            if !isEnabled { stop() }
        }
    }

    private(set) var nowPlaying: Recording?

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var sessionActive = false

    override init() {
        let defaults = UserDefaults.standard
        // Straight into storage: reading the setting must not write it back. On by default.
        _isEnabled = defaults.object(forKey: Self.enabledKey) == nil ? true : defaults.bool(forKey: Self.enabledKey)
        super.init()
    }

    /// Whether a recording exists for this animal, in the app language or the fallback language.
    func hasClip(_ clip: NarrationClip, for animal: Animal) -> Bool {
        Self.url(for: Self.recording(clip, animal)) != nil
    }

    func isPlaying(_ clip: NarrationClip, for animal: Animal) -> Bool {
        nowPlaying == Self.recording(clip, animal)
    }

    func play(_ clip: NarrationClip, for animal: Animal) {
        play(Self.recording(clip, animal))
    }

    /// The good-night text when the daily play time is over.
    func playBedtime() {
        play("bedtime")
    }

    /// Starts a recording; whatever was playing before stops.
    private func play(_ recording: Recording) {
        guard isEnabled, let url = Self.url(for: recording) else { return }
        player?.stop()
        guard let newPlayer = try? AVAudioPlayer(contentsOf: url) else {
            print("Bilderwald: could not open \(url.lastPathComponent)")
            stop()
            return
        }
        newPlayer.delegate = self
        newPlayer.prepareToPlay()
        player = newPlayer
        nowPlaying = recording
        sessionActive = true
        // Activating the audio session can block, so it happens off the main thread; playback starts afterwards.
        let id = ObjectIdentifier(newPlayer)
        Self.sessionQueue.async {
            Self.activateSession()
            Task { @MainActor in self.start(id) }
        }
    }

    /// Plays the recording, or stops it if it is already playing.
    func toggle(_ clip: NarrationClip, for animal: Animal) {
        if isPlaying(clip, for: animal) { stop() } else { play(clip, for: animal) }
    }

    func stop() {
        player?.stop()
        player = nil
        nowPlaying = nil
        // Only hand the audio back to other apps if the narrator actually took it.
        guard sessionActive else { return }
        sessionActive = false
        Self.sessionQueue.async { Self.deactivateSession() }
    }

    private func start(_ id: ObjectIdentifier) {
        guard let player, ObjectIdentifier(player) == id else { return }
        player.play()
    }

    private func finished(_ id: ObjectIdentifier) {
        guard let player, ObjectIdentifier(player) == id else { return }
        stop()
    }

    // MARK: - Audio session

    /// Serial queue, so activating and deactivating always happen in the order they were asked for.
    private nonisolated static let sessionQueue = DispatchQueue(label: "de.pluralog.Bilderwald.audioSession")

    private nonisolated static func activateSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            // Spoken audio over other apps' sound, which is only turned down while the narrator speaks.
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            print("Bilderwald: audio session could not start: \(error)")
        }
    }

    private nonisolated static func deactivateSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private static func recording(_ clip: NarrationClip, _ animal: Animal) -> Recording {
        "\(animal.id).\(clip.rawValue)"
    }

    /// `Content/Audio/<recording>.<language>.m4a`, in the app language or the fallback language.
    private static func url(for recording: Recording) -> URL? {
        for language in ContentLanguage.preferred {
            if let url = Bundle.main.url(forResource: "\(recording).\(language).m4a", withExtension: nil) {
                return url
            }
        }
        return nil
    }
}

extension Narrator: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let id = ObjectIdentifier(player)
        Task { @MainActor in self.finished(id) }
    }
}
