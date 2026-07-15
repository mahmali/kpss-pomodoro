import SwiftUI

/// GitHub-style weekly grid: rows = weeks, columns = days (Pzt-Paz).
/// Spans from the week containing today up to (and including) the week
/// containing the exam date. Cell color intensity reflects how much of the
/// daily goal was met; today has a distinct outline; future cells are muted.
struct WeeklyHeatmapView: View {
    @EnvironmentObject var store: AppStore
    @AppStorage("examDate") private var examTimestamp: Double = ExamDate.defaultTimestamp
    @AppStorage(DailyGoal.storageKey) private var dailyGoalMinutes: Int = DailyGoal.defaultMinutes

    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2 // Monday
        c.locale = Locale(identifier: "tr_TR")
        return c
    }()

    private let dayInitials = ["Pzt", "Sal", "Çrş", "Prş", "Cum", "Cmt", "Paz"]

    private var examDate: Date { Date(timeIntervalSince1970: examTimestamp) }

    /// Weeks (as start-of-week dates) from the current week up to and
    /// including the exam week.
    private var weeks: [Date] {
        guard let currentWeek = weekStart(for: Date()),
              let examWeek = weekStart(for: examDate) else { return [] }
        var out: [Date] = []
        var cursor = currentWeek
        while cursor <= examWeek {
            out.append(cursor)
            guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: cursor) else { break }
            cursor = next
        }
        return out
    }

    private func weekStart(for date: Date) -> Date? {
        let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return calendar.date(from: comps)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            weekdayHeaderRow
            weeksGrid
            legend
        }
    }

    // MARK: - Sections

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Haftalık İlerleme")
                .font(.system(size: 17, weight: .semibold, design: .serif))
            Spacer()
            Text("\(weeks.count) hafta • sınava kadar")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var weekdayHeaderRow: some View {
        HStack(spacing: 6) {
            Text("Hafta")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 68, alignment: .leading)
            ForEach(dayInitials, id: \.self) { day in
                Text(day)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var weeksGrid: some View {
        VStack(spacing: 4) {
            ForEach(weeks, id: \.self) { weekStart in
                weekRow(startingAt: weekStart)
            }
        }
    }

    private func weekRow(startingAt start: Date) -> some View {
        HStack(spacing: 6) {
            Text(rangeLabel(for: start))
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(width: 68, alignment: .leading)
                .monospacedDigit()

            ForEach(0..<7, id: \.self) { offset in
                if let day = calendar.date(byAdding: .day, value: offset, to: start) {
                    cell(for: day)
                        .frame(maxWidth: .infinity)
                } else {
                    Rectangle().fill(Color.clear).frame(maxWidth: .infinity, maxHeight: 28)
                }
            }
        }
    }

    private func cell(for day: Date) -> some View {
        let today = calendar.startOfDay(for: Date())
        let cellDay = calendar.startOfDay(for: day)
        let isToday = calendar.isDate(day, inSameDayAs: today)
        let isPast = cellDay < today
        let isFuture = cellDay > today
        let isBeyondExam = cellDay > calendar.startOfDay(for: examDate)

        let activeHours: Set<Int> = (isPast || isToday) ? store.activeHours(on: day) : []
        let mins = (isPast || isToday) ? store.minutes(on: day) : 0
        let hitGoal = mins >= dailyGoalMinutes && dailyGoalMinutes > 0

        let workColor = Color(hex: "#4E7548")!         // moss green — worked hour
        let todayColor = Color(hex: "#C56B4A")!        // terracotta — today outline
        let goalBorder = Color(hex: "#4E7548")!        // green — goal-hit outline

        return ZStack {
            // Base cell background
            RoundedRectangle(cornerRadius: 4)
                .fill(baseBackground(isBeyondExam: isBeyondExam, isFuture: isFuture))
                .aspectRatio(1, contentMode: .fit)

            // 24 hourly stripes overlay (past/today only)
            if !isFuture && !isBeyondExam {
                GeometryReader { proxy in
                    HStack(spacing: 0) {
                        ForEach(0..<24, id: \.self) { hour in
                            Rectangle()
                                .fill(activeHours.contains(hour) ? workColor : Color.clear)
                        }
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                }
                .aspectRatio(1, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 4))
            }

            // Goal-hit border (subtle green outline)
            if hitGoal {
                RoundedRectangle(cornerRadius: 4)
                    .stroke(goalBorder, lineWidth: 1.5)
                    .aspectRatio(1, contentMode: .fit)
            }

            // Today outline (takes precedence over goal border visually)
            if isToday {
                RoundedRectangle(cornerRadius: 4)
                    .stroke(todayColor, lineWidth: 1.8)
                    .aspectRatio(1, contentMode: .fit)
            }

            // Day-of-month number, high-contrast readable pill
            Text("\(calendar.component(.day, from: day))")
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundStyle(dayNumberForeground(hasActivity: !activeHours.isEmpty,
                                                     isFuture: isFuture,
                                                     isBeyondExam: isBeyondExam,
                                                     isToday: isToday))
                .padding(.horizontal, 3)
                .padding(.vertical, 1)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(dayNumberBackground(hasActivity: !activeHours.isEmpty,
                                                  isToday: isToday))
                )
                .monospacedDigit()
        }
        .frame(minHeight: 28)
        .help(tooltip(for: day,
                      mins: mins,
                      activeHours: activeHours,
                      isFuture: isFuture,
                      isBeyondExam: isBeyondExam))
    }

    private func baseBackground(isBeyondExam: Bool, isFuture: Bool) -> Color {
        if isBeyondExam { return Color.primary.opacity(0.03) }
        if isFuture { return Color.primary.opacity(0.06) }
        return Color.primary.opacity(0.08)
    }

    private func dayNumberForeground(hasActivity: Bool,
                                     isFuture: Bool,
                                     isBeyondExam: Bool,
                                     isToday: Bool) -> Color {
        if isBeyondExam { return Color.secondary.opacity(0.5) }
        if isFuture { return Color.secondary.opacity(0.6) }
        if hasActivity { return .primary }
        return isToday ? Color(hex: "#C56B4A")! : .secondary
    }

    private func dayNumberBackground(hasActivity: Bool, isToday: Bool) -> Color {
        // Faint white plate so the number stays readable when green stripes
        // fall behind it. Only when there's activity or on today's cell.
        if hasActivity {
            return Color(nsColor: .windowBackgroundColor).opacity(0.72)
        }
        if isToday {
            return Color(nsColor: .windowBackgroundColor).opacity(0.60)
        }
        return .clear
    }

    private func rangeLabel(for weekStart: Date) -> String {
        guard let end = calendar.date(byAdding: .day, value: 6, to: weekStart) else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        // If both start and end are in the same month → "1-7 Tem"
        // Otherwise → "29 Tem-4 Ağu"
        let startMonth = calendar.component(.month, from: weekStart)
        let endMonth = calendar.component(.month, from: end)
        if startMonth == endMonth {
            f.dateFormat = "d"
            let s = f.string(from: weekStart)
            f.dateFormat = "d MMM"
            let e = f.string(from: end)
            return "\(s)-\(e)"
        } else {
            f.dateFormat = "d MMM"
            let s = f.string(from: weekStart)
            let e = f.string(from: end)
            return "\(s)-\(e)"
        }
    }

    private func tooltip(for day: Date,
                         mins: Int,
                         activeHours: Set<Int>,
                         isFuture: Bool,
                         isBeyondExam: Bool) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "d MMMM EEEE"
        let dateStr = f.string(from: day)
        if isBeyondExam { return "\(dateStr) — sınav sonrası" }
        if isFuture { return "\(dateStr) — henüz gelmedi" }
        if mins == 0 { return "\(dateStr) — kayıt yok" }
        let hitStr = mins >= dailyGoalMinutes ? " ✓ hedef tutturuldu" : ""
        let hoursStr = activeHours.sorted().map { String(format: "%02d", $0) }.joined(separator: ", ")
        return "\(dateStr) — \(mins) dk\(hitStr)\nAktif saatler: \(hoursStr)"
    }

    private var legend: some View {
        HStack(spacing: 14) {
            // Sample cell showing 24 hourly slots with a few painted
            HStack(spacing: 4) {
                sampleCell(activeHours: [9, 10, 11, 14, 15, 16, 20, 21])
                Text("Çalışılan saatler yeşile boyanır (24 dilim = 24 saat)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 3)
                    .stroke(Color(hex: "#4E7548")!, lineWidth: 1.5)
                    .frame(width: 14, height: 14)
                Text("Hedef ✓").font(.caption2).foregroundStyle(.secondary)
            }
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 3)
                    .stroke(Color(hex: "#C56B4A")!, lineWidth: 1.5)
                    .frame(width: 14, height: 14)
                Text("Bugün").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.top, 4)
    }

    private func sampleCell(activeHours: Set<Int>) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 3)
                .fill(Color.primary.opacity(0.08))
            HStack(spacing: 0) {
                ForEach(0..<24, id: \.self) { hour in
                    Rectangle()
                        .fill(activeHours.contains(hour) ? Color(hex: "#4E7548")! : Color.clear)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 3))
        }
        .frame(width: 44, height: 14)
    }
}
