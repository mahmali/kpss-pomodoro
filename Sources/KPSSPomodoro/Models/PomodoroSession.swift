import Foundation

struct PomodoroSession: Identifiable, Codable {
    var id: UUID = UUID()
    var topicId: UUID?
    var startedAt: Date
    var durationSeconds: Int
    var note: String = ""

    var durationMinutes: Int { durationSeconds / 60 }
}
