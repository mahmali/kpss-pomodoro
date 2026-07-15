import Foundation

struct VideoItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var url: String
    var watched: Bool = false
    var topicId: UUID?
}

struct VideoPlaylist: Identifiable, Codable {
    var id: UUID = UUID()
    var name: String
    var url: String
    var videos: [VideoItem] = []
}
