import SwiftUI

enum SidebarSection: String, CaseIterable, Identifiable {
    case study = "Çalış"
    case stats = "İstatistikler"
    case settings = "Ayarlar"

    var id: String { rawValue }
    var systemImage: String {
        switch self {
        case .study: return "timer"
        case .stats: return "chart.bar.xaxis"
        case .settings: return "gearshape"
        }
    }
}

struct MainView: View {
    @EnvironmentObject var timer: PomodoroTimer
    @EnvironmentObject var store: AppStore
    @State private var selection: SidebarSection = .study

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $selection) {
                ForEach(SidebarSection.allCases) { section in
                    Label(section.rawValue, systemImage: section.systemImage)
                        .tag(section)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            Group {
                switch selection {
                case .study:    StudyView()
                case .stats:    StatsView()
                case .settings: SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .onAppear {
            timer.onFocusCompleted = { [weak store, weak timer] result in
                store?.recordSession(topicId: result.topicId, seconds: result.seconds)
                if timer?.autoMarkVideoWatched == true,
                   let pid = result.playlistId, let vid = result.videoId {
                    store?.markVideoWatched(playlistId: pid, videoId: vid)
                }
            }
        }
    }
}
