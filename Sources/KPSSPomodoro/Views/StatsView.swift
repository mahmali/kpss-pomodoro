import SwiftUI

struct StatsView: View {
    @EnvironmentObject var store: AppStore
    @AppStorage(DailyGoal.storageKey) private var dailyGoalMinutes: Int = DailyGoal.defaultMinutes

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header

                kpiRow

                heatmapCard

                topicShareCard

                Spacer(minLength: 12)
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 40)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("İstatistikler")
                .font(.system(size: 32, weight: .bold, design: .serif))
            Text("Günlük çalışma ilerlemen ve konu dağılımın.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - KPI row

    private var kpiRow: some View {
        let today = store.minutesToday()
        let yesterday = store.minutesYesterday()
        let week = store.minutesThisWeek()
        let streak = store.currentStreak(goalMinutes: dailyGoalMinutes)
        return HStack(spacing: 12) {
            KPICard(title: "Bugün",
                    value: durationText(today),
                    footer: goalFooter(today),
                    icon: "sun.max.fill",
                    tint: Color(hex: "#C48A3D")!)
            KPICard(title: "Dün",
                    value: durationText(yesterday),
                    footer: yesterdayFooter(yesterday),
                    icon: "moon.fill",
                    tint: Color(hex: "#7A4A78")!)
            KPICard(title: "Bu Hafta",
                    value: durationText(week),
                    footer: "\(store.sessions.count) toplam pomodoro",
                    icon: "calendar",
                    tint: Color(hex: "#3B4F94")!)
            KPICard(title: "Seri",
                    value: "\(streak) gün",
                    footer: streakFooter(streak),
                    icon: "flame.fill",
                    tint: Color(hex: "#C56B4A")!)
        }
    }

    private func goalFooter(_ mins: Int) -> String {
        let pct = dailyGoalMinutes > 0 ? Int(Double(mins) / Double(dailyGoalMinutes) * 100) : 0
        if mins >= dailyGoalMinutes { return "hedef aşıldı ✓" }
        return "hedef: \(durationText(dailyGoalMinutes)) (\(pct)%)"
    }

    private func yesterdayFooter(_ mins: Int) -> String {
        if mins == 0 { return "çalışma kaydedilmedi" }
        return mins >= dailyGoalMinutes ? "hedef tutturuldu ✓" : "hedefin altında"
    }

    private func streakFooter(_ streak: Int) -> String {
        let last14 = store.goalHitDays(lastN: 14, goalMinutes: dailyGoalMinutes)
        return "son 14 günde \(last14) hedef"
    }

    // MARK: - Weekly heatmap card

    private var heatmapCard: some View {
        WeeklyHeatmapView()
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 14)
                            .fill(Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1))
            .shadow(color: .black.opacity(0.03), radius: 8, y: 2)
    }

    // MARK: - Topic share

    private var topicShareCard: some View {
        let items: [(StudyTopic, Int)] = store.topics.map {
            ($0, store.minutesThisWeek(topicId: $0.id))
        }.filter { $0.1 > 0 }
        let total = max(1, items.reduce(0) { $0 + $1.1 })

        return VStack(alignment: .leading, spacing: 12) {
            Text("Konu Dağılımı (Bu Hafta)")
                .font(.system(size: 17, weight: .semibold, design: .serif))

            if items.isEmpty {
                Text("Bu hafta hiç oturum kaydedilmedi.")
                    .foregroundStyle(.secondary)
                    .font(.callout)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 10) {
                    ForEach(items, id: \.0.id) { topic, mins in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Circle().fill(topic.color).frame(width: 10, height: 10)
                                Text(topic.name)
                                    .font(.system(size: 13, weight: .medium))
                                Spacer()
                                Text("\(durationText(mins))")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                Text("(\(Int(Double(mins) / Double(total) * 100))%)")
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(topic.color)
                            }
                            GeometryReader { proxy in
                                Capsule()
                                    .fill(topic.color.opacity(0.18))
                                    .overlay(alignment: .leading) {
                                        Capsule()
                                            .fill(topic.color)
                                            .frame(width: proxy.size.width * Double(mins) / Double(total))
                                    }
                            }
                            .frame(height: 8)
                        }
                    }
                }
            }
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 14)
                        .fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1))
        .shadow(color: .black.opacity(0.03), radius: 8, y: 2)
    }

    // MARK: - Helpers

    private func durationText(_ mins: Int) -> String {
        let h = mins / 60
        let m = mins % 60
        if h == 0 { return "\(m) dk" }
        if m == 0 { return "\(h) sa" }
        return "\(h) sa \(m) dk"
    }
}

private struct KPICard: View {
    let title: String
    let value: String
    let footer: String
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(footer)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12)
                        .fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 12)
                    .stroke(tint.opacity(0.25), lineWidth: 1))
        .shadow(color: .black.opacity(0.03), radius: 6, y: 2)
    }
}

