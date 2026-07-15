import SwiftUI

enum ExamDate {
    /// Default: KPSS Lisans 2026 — 6 Eylül 2026.
    static let defaultTimestamp: TimeInterval = {
        var comps = DateComponents()
        comps.year = 2026; comps.month = 9; comps.day = 6
        comps.hour = 10; comps.minute = 0
        return (Calendar.current.date(from: comps) ?? Date()).timeIntervalSince1970
    }()

    static func daysUntil(_ date: Date, from now: Date = Date()) -> Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: now)
        let target = cal.startOfDay(for: date)
        return cal.dateComponents([.day], from: start, to: target).day ?? 0
    }

    static func formatted(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "d MMMM yyyy, EEEE"
        return f.string(from: date)
    }
}

struct ExamCountdownView: View {
    @AppStorage("examDate") private var examTimestamp: Double = ExamDate.defaultTimestamp
    @AppStorage("studyStartedAt") private var studyStartedAt: Double = Date().timeIntervalSince1970

    private var examDate: Date { Date(timeIntervalSince1970: examTimestamp) }
    private var startedAt: Date { Date(timeIntervalSince1970: studyStartedAt) }
    private var days: Int { ExamDate.daysUntil(examDate) }

    /// Fraction of the personal study window that has already elapsed.
    private var elapsedFraction: Double {
        let total = examDate.timeIntervalSince(startedAt)
        guard total > 0 else { return days <= 0 ? 1 : 0 }
        let done = Date().timeIntervalSince(startedAt)
        return min(1.0, max(0.0, done / total))
    }

    private var elapsedPercent: Int { Int(elapsedFraction * 100) }

    private var totalDays: Int {
        max(0, ExamDate.daysUntil(examDate, from: startedAt))
    }

    private var daysDone: Int { max(0, totalDays - max(days, 0)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "graduationcap.fill")
                    .foregroundStyle(color)
                Text(headline)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Spacer()
                Text("\(daysDone) / \(max(totalDays, daysDone)) gün")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Text("(\(elapsedPercent)%)")
                    .monospacedDigit()
                    .fontWeight(.semibold)
                    .foregroundStyle(color)
            }

            GeometryReader { proxy in
                RoundedRectangle(cornerRadius: 5)
                    .fill(color.opacity(0.18))
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 5)
                            .fill(color)
                            .frame(width: max(0, proxy.size.width * elapsedFraction))
                            .animation(.easeInOut(duration: 0.3), value: elapsedFraction)
                    }
            }
            .frame(height: 10)

            HStack {
                Text("KPSS Lisans")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(ExamDate.formatted(examDate))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 10).fill(color.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(color.opacity(0.30)))
    }

    private var headline: String {
        switch days {
        case ..<0:  return "Sınav geçti (\(-days) gün önce)"
        case 0:     return "Sınav bugün — bol şans!"
        case 1:     return "Sınava 1 gün kaldı"
        default:    return "Sınava \(days) gün kaldı"
        }
    }

    private var color: Color {
        switch days {
        case ..<0:  return .gray
        case 0...7: return .red
        case 8...30: return .orange
        default:     return .accentColor
        }
    }
}
