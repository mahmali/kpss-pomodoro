import Foundation
import Combine
import CryptoKit

extension Data {
    func sha256Hex() -> String {
        SHA256.hash(data: self).map { String(format: "%02x", $0) }.joined()
    }
}

@MainActor
final class AppStore: ObservableObject {
    @Published var topics: [StudyTopic] = []
    @Published var sessions: [PomodoroSession] = []
    @Published var playlists: [VideoPlaylist] = []

    private let fileURL: URL

    init() {
        let dir = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("KPSSPomodoro", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("store.json")
        load()
        importBundledSeedIfNeeded()
    }

    // MARK: - Topics

    func addTopic(name: String, colorHex: String) {
        topics.append(.init(name: name, colorHex: colorHex))
        save()
    }

    func deleteTopic(_ topic: StudyTopic) {
        topics.removeAll { $0.id == topic.id }
        save()
    }

    // MARK: - Sessions

    func recordSession(topicId: UUID?, seconds: TimeInterval) {
        sessions.append(.init(topicId: topicId,
                              startedAt: Date().addingTimeInterval(-seconds),
                              durationSeconds: Int(seconds)))
        save()
    }

    /// Marks a video as watched (idempotent). Used when a focus session
    /// tied to a specific video completes.
    func markVideoWatched(playlistId: UUID, videoId: UUID) {
        guard let pIdx = playlists.firstIndex(where: { $0.id == playlistId }),
              let vIdx = playlists[pIdx].videos.firstIndex(where: { $0.id == videoId }) else { return }
        if !playlists[pIdx].videos[vIdx].watched {
            playlists[pIdx].videos[vIdx].watched = true
            save()
        }
    }

    // MARK: - Playlists

    func addPlaylist(name: String, url: String) {
        playlists.append(.init(name: name, url: url))
        save()
    }

    func addVideo(to playlistId: UUID, title: String, url: String, topicId: UUID?) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        playlists[idx].videos.append(.init(title: title, url: url, topicId: topicId))
        save()
    }

    func toggleWatched(playlistId: UUID, videoId: UUID) {
        guard let pIdx = playlists.firstIndex(where: { $0.id == playlistId }),
              let vIdx = playlists[pIdx].videos.firstIndex(where: { $0.id == videoId }) else { return }
        playlists[pIdx].videos[vIdx].watched.toggle()
        save()
    }

    func removeVideo(playlistId: UUID, videoId: UUID) {
        guard let pIdx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        playlists[pIdx].videos.removeAll { $0.id == videoId }
        save()
    }

    func removePlaylist(_ playlist: VideoPlaylist) {
        playlists.removeAll { $0.id == playlist.id }
        save()
    }

    // MARK: - Stats helpers

    func minutesToday(topicId: UUID? = nil) -> Int {
        let cal = Calendar.current
        return sessions
            .filter { cal.isDateInToday($0.startedAt) }
            .filter { topicId == nil || $0.topicId == topicId }
            .reduce(0) { $0 + $1.durationMinutes }
    }

    func minutesYesterday(topicId: UUID? = nil) -> Int {
        let cal = Calendar.current
        return sessions
            .filter { cal.isDateInYesterday($0.startedAt) }
            .filter { topicId == nil || $0.topicId == topicId }
            .reduce(0) { $0 + $1.durationMinutes }
    }

    /// Count of consecutive days (walking back from today) where daily minutes
    /// met or exceeded `goalMinutes`. Today counts if either it already met
    /// the goal or is still ongoing (allow grace).
    func currentStreak(goalMinutes: Int) -> Int {
        guard goalMinutes > 0 else { return 0 }
        let cal = Calendar.current
        var streak = 0
        var day = cal.startOfDay(for: Date())
        while true {
            let total = sessions
                .filter { cal.isDate($0.startedAt, inSameDayAs: day) }
                .reduce(0) { $0 + $1.durationMinutes }
            if total >= goalMinutes {
                streak += 1
            } else if cal.isDateInToday(day) {
                // Today doesn't break the streak yet — just skip counting it.
            } else {
                break
            }
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return streak
    }

    /// Count of days in the last N (excluding today) where daily minutes met
    /// or exceeded `goalMinutes`.
    func goalHitDays(lastN n: Int, goalMinutes: Int) -> Int {
        guard goalMinutes > 0, n > 0 else { return 0 }
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var count = 0
        for offset in 1...n {
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
            let total = sessions
                .filter { cal.isDate($0.startedAt, inSameDayAs: day) }
                .reduce(0) { $0 + $1.durationMinutes }
            if total >= goalMinutes { count += 1 }
        }
        return count
    }

    func minutesThisWeek(topicId: UUID? = nil) -> Int {
        let cal = Calendar.current
        let now = Date()
        guard let weekStart = cal.dateInterval(of: .weekOfYear, for: now)?.start else { return 0 }
        return sessions
            .filter { $0.startedAt >= weekStart }
            .filter { topicId == nil || $0.topicId == topicId }
            .reduce(0) { $0 + $1.durationMinutes }
    }

    /// Set of 0…23 hours that had *any* recorded activity on the given day.
    /// A session that crosses hour boundaries paints every hour it touches.
    func activeHours(on date: Date) -> Set<Int> {
        let cal = Calendar.current
        var hours = Set<Int>()
        for s in sessions {
            let end = s.startedAt.addingTimeInterval(TimeInterval(s.durationSeconds))
            // Skip sessions that don't overlap the target day
            let dayStart = cal.startOfDay(for: date)
            guard let dayEnd = cal.date(byAdding: .day, value: 1, to: dayStart) else { continue }
            if end <= dayStart || s.startedAt >= dayEnd { continue }

            // Clip to the day and walk hour by hour
            let start = max(s.startedAt, dayStart)
            let stop = min(end, dayEnd)
            var cursor = start
            while cursor < stop {
                let hour = cal.component(.hour, from: cursor)
                hours.insert(hour)
                // Advance to next hour boundary
                guard let nextHour = cal.nextDate(after: cursor,
                                                  matching: DateComponents(minute: 0, second: 0),
                                                  matchingPolicy: .nextTime,
                                                  direction: .forward) else { break }
                cursor = nextHour
            }
        }
        return hours
    }

    /// Total minutes recorded on the calendar day containing `date`.
    func minutes(on date: Date, topicId: UUID? = nil) -> Int {
        let cal = Calendar.current
        return sessions
            .filter { cal.isDate($0.startedAt, inSameDayAs: date) }
            .filter { topicId == nil || $0.topicId == topicId }
            .reduce(0) { $0 + $1.durationMinutes }
    }

    func minutesPerDay(lastNDays n: Int) -> [(Date, Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var out: [(Date, Int)] = []
        for offset in stride(from: n - 1, through: 0, by: -1) {
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
            let mins = sessions
                .filter { cal.isDate($0.startedAt, inSameDayAs: day) }
                .reduce(0) { $0 + $1.durationMinutes }
            out.append((day, mins))
        }
        return out
    }

    // MARK: - Full reset

    /// Wipes topics, sessions, playlists and the "seed already imported" hash
    /// so the next launch re-seeds from bundled data. Used by the "Uygulamayı
    /// Sıfırla" action in Settings.
    func resetAll() {
        topics.removeAll()
        sessions.removeAll()
        playlists.removeAll()
        UserDefaults.standard.removeObject(forKey: "seed.contentHash")
        save()
        // Re-seed immediately so the user sees fresh data without restarting.
        importBundledSeedIfNeeded()
    }

    // MARK: - Per-topic video progress

    struct TopicProgress: Identifiable {
        let topic: StudyTopic
        let watched: Int
        let total: Int
        var id: UUID { topic.id }
        var fraction: Double { total > 0 ? Double(watched) / Double(total) : 0 }
        var percent: Int { total > 0 ? Int((Double(watched) / Double(total)) * 100) : 0 }
    }

    /// Aggregates video progress per topic across every playlist. Only topics
    /// that have at least one video attached appear in the result.
    func topicVideoProgress() -> [TopicProgress] {
        var buckets: [UUID: (watched: Int, total: Int)] = [:]
        for pl in playlists {
            for v in pl.videos {
                guard let tid = v.topicId else { continue }
                var b = buckets[tid] ?? (0, 0)
                b.total += 1
                if v.watched { b.watched += 1 }
                buckets[tid] = b
            }
        }
        return topics.compactMap { topic in
            guard let b = buckets[topic.id] else { return nil }
            return TopicProgress(topic: topic, watched: b.watched, total: b.total)
        }
        .sorted { $0.topic.name.localizedCompare($1.topic.name) == .orderedAscending }
    }

    // MARK: - Seed import

    /// External JSON schema (matches scripts/build_seed.py output).
    struct SeedFile: Codable {
        struct SeedTopic: Codable {
            var name: String
            var colorHex: String?
        }
        struct SeedVideo: Codable {
            var title: String
            var url: String
        }
        struct SeedPlaylist: Codable {
            var name: String
            var url: String
            var topic: String?
            var videos: [SeedVideo]
        }
        var topics: [SeedTopic]?
        var playlists: [SeedPlaylist]
    }

    enum SeedMergeStrategy {
        case skipExisting   // don't add a playlist if same URL already present
        case addAlways      // always append (creates duplicates)
        case replace        // wipe existing playlists first
    }

    /// Imports a seed file. Adds any topic that doesn't already exist by name,
    /// then adds playlists+videos according to the merge strategy.
    @discardableResult
    func importSeed(from url: URL, strategy: SeedMergeStrategy = .skipExisting) -> (topicsAdded: Int, playlistsAdded: Int, videosAdded: Int) {
        guard let data = try? Data(contentsOf: url),
              let seed = try? JSONDecoder().decode(SeedFile.self, from: data) else {
            return (0, 0, 0)
        }
        return apply(seed: seed, strategy: strategy)
    }

    @discardableResult
    private func apply(seed: SeedFile, strategy: SeedMergeStrategy) -> (Int, Int, Int) {
        var addedTopics = 0, addedPlaylists = 0, addedVideos = 0

        // Topics: add by name if not present; if present, refresh colorHex
        // from the seed (canonical palette lives in seed).
        for st in seed.topics ?? [] {
            if let idx = topics.firstIndex(where: {
                $0.name.caseInsensitiveCompare(st.name) == .orderedSame
            }) {
                if let newColor = st.colorHex, topics[idx].colorHex != newColor {
                    topics[idx].colorHex = newColor
                }
            } else {
                topics.append(.init(name: st.name, colorHex: st.colorHex ?? "#3949AB"))
                addedTopics += 1
            }
        }

        if strategy == .replace {
            playlists.removeAll()
        }

        for sp in seed.playlists {
            if strategy == .skipExisting,
               playlists.contains(where: { $0.url == sp.url }) {
                continue
            }
            let topicId = sp.topic.flatMap { name in
                topics.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })?.id
            }
            var pl = VideoPlaylist(name: sp.name, url: sp.url)
            for v in sp.videos {
                pl.videos.append(.init(title: v.title, url: v.url, topicId: topicId))
                addedVideos += 1
            }
            playlists.append(pl)
            addedPlaylists += 1
        }

        save()
        return (addedTopics, addedPlaylists, addedVideos)
    }

    /// Loads Resources/seed.json from the app bundle. Re-imports if the file's
    /// content hash differs from the last one processed (so shipping a new
    /// seed.json in an updated build auto-applies without wiping user data;
    /// `.skipExisting` prevents duplicates).
    private func importBundledSeedIfNeeded() {
        guard let url = Bundle.module.url(forResource: "seed", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return }

        // Skip if bundled seed is empty
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           (obj["playlists"] as? [Any])?.isEmpty ?? true,
           (obj["topics"] as? [Any])?.isEmpty ?? true {
            return
        }

        let hash = data.sha256Hex()
        let key = "seed.contentHash"
        if UserDefaults.standard.string(forKey: key) == hash { return }

        guard let seed = try? JSONDecoder().decode(SeedFile.self, from: data) else { return }
        let result = apply(seed: seed, strategy: .skipExisting)
        UserDefaults.standard.set(hash, forKey: key)
        NSLog("KPSSPomodoro seed imported: +\(result.0) topics, +\(result.1) playlists, +\(result.2) videos")
    }

    // MARK: - Persistence

    private struct Persisted: Codable {
        var topics: [StudyTopic]
        var sessions: [PomodoroSession]
        var playlists: [VideoPlaylist]
    }

    func save() {
        let data = Persisted(topics: topics, sessions: sessions, playlists: playlists)
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let bytes = try encoder.encode(data)
            try bytes.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("KPSSPomodoro save error: \(error)")
        }
    }

    private func load() {
        guard let bytes = try? Data(contentsOf: fileURL) else {
            self.topics = StudyTopic.defaults
            save()
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let data = try? decoder.decode(Persisted.self, from: bytes) {
            self.topics = data.topics
            self.sessions = data.sessions
            self.playlists = data.playlists
        } else {
            self.topics = StudyTopic.defaults
        }
    }
}
