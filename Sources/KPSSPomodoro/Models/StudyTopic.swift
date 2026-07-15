import Foundation
import SwiftUI

struct StudyTopic: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var colorHex: String
    var targetMinutesPerWeek: Int = 300

    var color: Color { Color(hex: colorHex) ?? .accentColor }

    // Warm editorial jewel-tone palette — desaturated for long study sessions,
    // readable on both light and dark surfaces.
    static let defaults: [StudyTopic] = [
        .init(name: "Türkçe",           colorHex: "#B4453D"),
        .init(name: "Matematik",        colorHex: "#3B4F94"),
        .init(name: "Geometri",         colorHex: "#207A6F"),
        .init(name: "Tarih",            colorHex: "#7B3948"),
        .init(name: "Coğrafya",         colorHex: "#4E7548"),
        .init(name: "Vatandaşlık",      colorHex: "#C48A3D"),
        .init(name: "Güncel Bilgiler",  colorHex: "#C56B4A"),
        .init(name: "Eğitim Bilimleri", colorHex: "#7A4A78")
    ]
}

extension Color {
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        let r = Double((v >> 16) & 0xFF) / 255.0
        let g = Double((v >> 8) & 0xFF) / 255.0
        let b = Double(v & 0xFF) / 255.0
        self = Color(red: r, green: g, blue: b)
    }
}
