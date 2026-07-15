import Foundation
import Combine
import AppKit
import UserNotifications

enum PomodoroPhase: String, Codable {
    case focus
    case shortBreak
    case longBreak
    case idle

    var title: String {
        switch self {
        case .focus: return "Odak"
        case .shortBreak: return "Kısa Mola"
        case .longBreak: return "Uzun Mola"
        case .idle: return "Hazır"
        }
    }

    var iconName: String {
        switch self {
        case .focus: return "brain.head.profile"
        case .shortBreak: return "cup.and.saucer.fill"
        case .longBreak: return "figure.walk"
        case .idle: return "timer"
        }
    }
}

@MainActor
final class PomodoroTimer: ObservableObject {
    @Published var phase: PomodoroPhase = .idle
    @Published var remaining: Int = 25 * 60
    @Published var isRunning: Bool = false
    @Published var completedFocusSessions: Int = 0
    @Published var currentTopicId: UUID?
    @Published var currentVideoId: UUID?
    @Published var currentPlaylistId: UUID?
    @Published var currentVideoTitle: String?

    @Published var focusMinutes: Int {
        didSet { UserDefaults.standard.set(focusMinutes, forKey: "focusMinutes"); resetIfIdle() }
    }
    @Published var shortBreakMinutes: Int {
        didSet { UserDefaults.standard.set(shortBreakMinutes, forKey: "shortBreakMinutes") }
    }
    @Published var longBreakMinutes: Int {
        didSet { UserDefaults.standard.set(longBreakMinutes, forKey: "longBreakMinutes") }
    }
    @Published var sessionsUntilLongBreak: Int {
        didSet { UserDefaults.standard.set(sessionsUntilLongBreak, forKey: "sessionsUntilLongBreak") }
    }

    // Sound / notifications
    @Published var soundEnabled: Bool {
        didSet { UserDefaults.standard.set(soundEnabled, forKey: "soundEnabled") }
    }
    @Published var soundName: String {
        didSet { UserDefaults.standard.set(soundName, forKey: "soundName") }
    }
    @Published var soundVolume: Float {
        didSet { UserDefaults.standard.set(soundVolume, forKey: "soundVolume") }
    }
    @Published var notificationsEnabled: Bool {
        didSet { UserDefaults.standard.set(notificationsEnabled, forKey: "notificationsEnabled") }
    }

    // Automation
    @Published var autoStartNextPhase: Bool {
        didSet { UserDefaults.standard.set(autoStartNextPhase, forKey: "autoStartNextPhase") }
    }
    @Published var autoMarkVideoWatched: Bool {
        didSet { UserDefaults.standard.set(autoMarkVideoWatched, forKey: "autoMarkVideoWatched") }
    }

    static var availableSounds: [String] { SoundLibrary.allSounds }

    private var ticker: AnyCancellable?
    private var sessionStartedAt: Date?

    struct FocusResult {
        let seconds: TimeInterval
        let topicId: UUID?
        let videoId: UUID?
        let playlistId: UUID?
    }

    var onFocusCompleted: ((FocusResult) -> Void)?

    init() {
        let d = UserDefaults.standard
        self.focusMinutes = d.object(forKey: "focusMinutes") as? Int ?? 25
        self.shortBreakMinutes = d.object(forKey: "shortBreakMinutes") as? Int ?? 5
        self.longBreakMinutes = d.object(forKey: "longBreakMinutes") as? Int ?? 15
        self.sessionsUntilLongBreak = d.object(forKey: "sessionsUntilLongBreak") as? Int ?? 4
        self.soundEnabled = d.object(forKey: "soundEnabled") as? Bool ?? true
        self.soundName = d.string(forKey: "soundName") ?? "Zil"
        self.soundVolume = (d.object(forKey: "soundVolume") as? Float) ?? 1.0
        self.notificationsEnabled = d.object(forKey: "notificationsEnabled") as? Bool ?? true
        self.autoStartNextPhase = d.object(forKey: "autoStartNextPhase") as? Bool ?? true
        self.autoMarkVideoWatched = d.object(forKey: "autoMarkVideoWatched") as? Bool ?? true
        self.remaining = self.focusMinutes * 60
    }

    var remainingText: String {
        let m = remaining / 60
        let s = remaining % 60
        return String(format: "%02d:%02d", m, s)
    }

    var progress: Double {
        let total: Int
        switch phase {
        case .focus, .idle: total = focusMinutes * 60
        case .shortBreak: total = shortBreakMinutes * 60
        case .longBreak: total = longBreakMinutes * 60
        }
        guard total > 0 else { return 0 }
        return 1.0 - Double(remaining) / Double(total)
    }

    func startFocus(topicId: UUID? = nil) {
        currentTopicId = topicId
        currentVideoId = nil
        currentPlaylistId = nil
        currentVideoTitle = nil
        phase = .focus
        remaining = focusMinutes * 60
        sessionStartedAt = Date()
        run()
    }

    /// Start a focus session bound to a specific video. On completion, the video
    /// is marked watched and the session recorded against the video's topic.
    func startFocus(video: VideoItem, playlist: VideoPlaylist) {
        currentTopicId = video.topicId
        currentVideoId = video.id
        currentPlaylistId = playlist.id
        currentVideoTitle = video.title
        phase = .focus
        remaining = focusMinutes * 60
        sessionStartedAt = Date()
        run()
    }

    func clearCurrentVideo() {
        currentVideoId = nil
        currentPlaylistId = nil
        currentVideoTitle = nil
    }

    func startShortBreak() {
        phase = .shortBreak
        remaining = shortBreakMinutes * 60
        run()
    }

    func startLongBreak() {
        phase = .longBreak
        remaining = longBreakMinutes * 60
        run()
    }

    func pause() {
        isRunning = false
        ticker?.cancel()
    }

    func resume() {
        guard phase != .idle else { return }
        run()
    }

    func reset() {
        pause()
        phase = .idle
        remaining = focusMinutes * 60
        sessionStartedAt = nil
    }

    func skip() {
        finishCurrentPhase()
    }

    private func resetIfIdle() {
        if phase == .idle { remaining = focusMinutes * 60 }
    }

    private func run() {
        ticker?.cancel()
        isRunning = true
        ticker = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.tick()
            }
    }

    private func tick() {
        if remaining > 0 {
            remaining -= 1
        } else {
            finishCurrentPhase()
        }
    }

    private func finishCurrentPhase() {
        ticker?.cancel()
        isRunning = false
        let completedPhase = phase

        if completedPhase == .focus {
            completedFocusSessions += 1
            let elapsed: TimeInterval
            if let start = sessionStartedAt {
                elapsed = max(1, min(Date().timeIntervalSince(start), Double(focusMinutes * 60)))
            } else {
                elapsed = Double(focusMinutes * 60)
            }
            onFocusCompleted?(.init(seconds: elapsed,
                                    topicId: currentTopicId,
                                    videoId: currentVideoId,
                                    playlistId: currentPlaylistId))
            let videoNote = currentVideoTitle.map { " — \($0)" } ?? ""
            notify(title: "Odak süresi bitti\(videoNote)",
                   body: "Kısa bir mola vakti — \(shortBreakMinutes) dk.")
            playChime()
            // Clear the video reference after we've reported it so break phase
            // and subsequent focus don't re-mark it.
            clearCurrentVideo()

            if autoStartNextPhase {
                if completedFocusSessions % sessionsUntilLongBreak == 0 {
                    startLongBreak()
                } else {
                    startShortBreak()
                }
            } else {
                phase = .idle
                remaining = focusMinutes * 60
            }
        } else if completedPhase == .shortBreak || completedPhase == .longBreak {
            notify(title: "Mola bitti", body: "Yeni bir odak turu başlıyor.")
            playChime()
            if autoStartNextPhase {
                startFocus(topicId: currentTopicId)
            } else {
                phase = .idle
                remaining = focusMinutes * 60
            }
        }
    }

    private func notify(title: String, body: String) {
        guard notificationsEnabled else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = soundEnabled ? .default : nil
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    private func playChime() {
        guard soundEnabled else { return }
        SoundLibrary.shared.play(soundName, volume: soundVolume)
    }

    /// Public helper for the settings "test" button.
    func previewSound() {
        SoundLibrary.shared.play(soundName, volume: soundVolume)
    }
}
