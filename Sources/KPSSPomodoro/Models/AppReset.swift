import Foundation

/// All UserDefaults keys the app touches. Kept in one place so we can wipe
/// them cleanly from a "reset" action.
enum AppReset {
    static let userDefaultsKeys: [String] = [
        // Pomodoro durations
        "focusMinutes",
        "shortBreakMinutes",
        "longBreakMinutes",
        "sessionsUntilLongBreak",
        // Sound & notifications
        "soundEnabled",
        "soundName",
        "soundVolume",
        "notificationsEnabled",
        // Automation
        "autoStartNextPhase",
        "autoMarkVideoWatched",
        // Exam / goal
        "examDate",
        "studyStartedAt",
        "dailyGoalMinutes",
        // Seed import state
        "seed.contentHash",
        // Split view frames
        "NSSplitView Subview Frames study.outer",
        "NSSplitView Subview Frames playlist.inner",
    ]

    /// Removes every UserDefaults key the app wrote.
    static func clearUserDefaults() {
        for k in userDefaultsKeys {
            UserDefaults.standard.removeObject(forKey: k)
        }
    }
}
