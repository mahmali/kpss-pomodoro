import SwiftUI

enum DailyGoal {
    /// Default: 4 hours of focused study per day.
    static let defaultMinutes: Int = 240
    static let storageKey = "dailyGoalMinutes"
}

struct DailyGoalView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var timer: PomodoroTimer
    @AppStorage(DailyGoal.storageKey) private var goalMinutes: Int = DailyGoal.defaultMinutes

    /// Live-updating estimate that includes the currently running focus.
    /// Includes elapsed time even when the focus is paused (phase stays .focus).
    private var minutesDoneToday: Int {
        let recorded = store.minutesToday()
        if timer.phase == .focus {
            let currentSeconds = (timer.focusMinutes * 60) - timer.remaining
            return recorded + max(0, currentSeconds / 60)
        }
        return recorded
    }

    private var fraction: Double {
        guard goalMinutes > 0 else { return 0 }
        return min(1.0, Double(minutesDoneToday) / Double(goalMinutes))
    }

    private var percent: Int { Int(fraction * 100) }

    private var barColor: Color {
        switch percent {
        case ..<40:  return .red
        case 40..<80: return .orange
        case 80..<100: return .accentColor
        default:      return .green
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "target")
                    .foregroundStyle(barColor)
                Text("Günlük Hedef")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Spacer()
                Text("\(minutesDoneToday) / \(goalMinutes) dk")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Text("(\(percent)%)")
                    .monospacedDigit()
                    .fontWeight(.semibold)
                    .foregroundStyle(barColor)
            }

            GeometryReader { proxy in
                RoundedRectangle(cornerRadius: 4)
                    .fill(barColor.opacity(0.18))
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(barColor)
                            .frame(width: max(0, proxy.size.width * fraction))
                            .animation(.easeInOut(duration: 0.3), value: fraction)
                    }
            }
            .frame(height: 10)

            HStack {
                Text(hoursMinutesText(minutesDoneToday) + " bitti")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if minutesDoneToday >= goalMinutes {
                    Label("Hedef aşıldı ✓", systemImage: "checkmark.seal.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                } else {
                    Text(hoursMinutesText(goalMinutes - minutesDoneToday) + " kaldı")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 10).fill(barColor.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(barColor.opacity(0.30)))
    }

    private func hoursMinutesText(_ mins: Int) -> String {
        let h = mins / 60
        let m = mins % 60
        if h == 0 { return "\(m) dk" }
        if m == 0 { return "\(h) sa" }
        return "\(h) sa \(m) dk"
    }
}
