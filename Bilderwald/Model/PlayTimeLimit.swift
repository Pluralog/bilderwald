import Foundation

/// Daily play-time limit. Counts seconds while the app is in the foreground and resets every day.
@Observable
final class PlayTimeLimit {
    static let minuteOptions = [10, 15, 20, 25, 30, 45, 60, 75, 90]
    static let defaultMinutes = 20
    static let extensionMinutes = 10

    private let defaults: UserDefaults

    var limitMinutes: Int { didSet { defaults.set(limitMinutes, forKey: Keys.limit) } }
    private(set) var secondsPlayed: Int { didSet { defaults.set(secondsPlayed, forKey: Keys.played) } }
    private var day: String { didSet { defaults.set(day, forKey: Keys.day) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.integer(forKey: Keys.limit)
        limitMinutes = Self.minuteOptions.contains(stored) ? stored : Self.defaultMinutes
        secondsPlayed = defaults.integer(forKey: Keys.played)
        day = defaults.string(forKey: Keys.day) ?? Self.today()
        startNewDayIfNeeded()
    }

    var isExpired: Bool { secondsPlayed >= limitMinutes * 60 }
    var minutesPlayed: Int { secondsPlayed / 60 }

    func tick(seconds: Int = 1) {
        startNewDayIfNeeded()
        secondsPlayed += seconds
    }

    /// Gives the child a few more minutes today.
    func extend() {
        secondsPlayed = max(0, limitMinutes * 60 - Self.extensionMinutes * 60)
    }

    func resetToday() {
        secondsPlayed = 0
    }

    private func startNewDayIfNeeded() {
        let today = Self.today()
        if day != today {
            day = today
            secondsPlayed = 0
        }
    }

    private static func today() -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        return "\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
    }

    private enum Keys {
        static let limit = "playTimeLimitMinutes"
        static let played = "playTimeSecondsToday"
        static let day = "playTimeDay"
    }
}
