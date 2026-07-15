import SwiftUI
import UserNotifications

@main
struct KPSSPomodoroApp: App {
    @StateObject private var timer = PomodoroTimer()
    @StateObject private var store = AppStore()

    init() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        // Persist the very first launch date once, so ExamCountdownView can
        // compute "days elapsed" from a stable anchor across launches.
        // If the app has already been used before this migration (any prior
        // UserDefaults key exists), back-date the anchor by one day so today
        // doesn't report "0 days elapsed" for a returning user.
        let d = UserDefaults.standard
        if d.object(forKey: "studyStartedAt") == nil {
            let hasPriorState = d.object(forKey: "seed.contentHash") != nil ||
                                d.object(forKey: "focusMinutes") != nil ||
                                d.object(forKey: "examDate") != nil
            let anchor = hasPriorState
                ? Date().addingTimeInterval(-86400)
                : Date()
            d.set(anchor.timeIntervalSince1970, forKey: "studyStartedAt")
        }
    }

    var body: some Scene {
        WindowGroup("KPSS Pomodoro") {
            MainView()
                .environmentObject(timer)
                .environmentObject(store)
                .frame(minWidth: 1100, minHeight: 640)
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            MenuBarView()
                .environmentObject(timer)
                .environmentObject(store)
        } label: {
            MenuBarLabel()
                .environmentObject(timer)
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuBarLabel: View {
    @EnvironmentObject var timer: PomodoroTimer

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: timer.phase.iconName)
            Text(timer.remainingText)
                .monospacedDigit()
        }
    }
}
