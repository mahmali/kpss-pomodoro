import SwiftUI
import AppKit

struct PlaylistView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var timer: PomodoroTimer
    @State private var selectedPlaylistId: UUID?

    var body: some View {
        PersistentHSplitView(autosaveName: "playlist.inner",
                             firstMin: 200,
                             secondMin: 300,
                             initialLeftFraction: 0.35) {
            PlaylistListPane(selection: $selectedPlaylistId)
                .environmentObject(store)
                .environmentObject(timer)
        } second: {
            Group {
                if let pl = store.playlists.first(where: { $0.id == selectedPlaylistId }) {
                    PlaylistDetailPane(playlist: pl)
                } else {
                    ContentUnavailable(text: "Sol taraftan bir video serisi seç.")
                }
            }
            .environmentObject(store)
            .environmentObject(timer)
        }
        .onAppear {
            if selectedPlaylistId == nil {
                selectedPlaylistId = store.playlists.first?.id
            }
        }
    }
}

private struct PlaylistListPane: View {
    @EnvironmentObject var store: AppStore
    @Binding var selection: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Video Serileri")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 4)

            ScrollView {
                VStack(spacing: 4) {
                    ForEach(store.playlists) { pl in
                        PlaylistRow(playlist: pl,
                                    isSelected: selection == pl.id) {
                            selection = pl.id
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }

            PlaylistTotalFooter()
        }
    }
}

private struct PlaylistTotalFooter: View {
    @EnvironmentObject var store: AppStore
    @AppStorage("examDate") private var examTimestamp: Double = ExamDate.defaultTimestamp

    private var totalWatched: Int {
        store.playlists.reduce(0) { $0 + $1.videos.filter(\.watched).count }
    }
    private var totalAll: Int {
        store.playlists.reduce(0) { $0 + $1.videos.count }
    }
    private var fraction: Double {
        totalAll > 0 ? Double(totalWatched) / Double(totalAll) : 0
    }
    private var percent: Int { Int(fraction * 100) }
    private var remaining: Int { totalAll - totalWatched }
    private var daysUntilExam: Int {
        ExamDate.daysUntil(Date(timeIntervalSince1970: examTimestamp))
    }

    private var target: String? {
        if remaining <= 0 { return "tamamlandı ✓" }
        if daysUntilExam <= 0 { return "sınav geçti • \(remaining) kaldı" }
        let per = Double(remaining) / Double(daysUntilExam)
        if per < 1 {
            let everyN = Int(ceil(1.0 / per))
            return "her \(everyN) günde 1 video"
        }
        return "günde \(Int(ceil(per))) video"
    }

    private var barColor: Color {
        if remaining <= 0 { return .green }
        if daysUntilExam <= 0 { return .red }
        let per = Double(remaining) / Double(daysUntilExam)
        switch per {
        case ..<1:  return .green
        case 1..<3: return .accentColor
        case 3..<5: return .orange
        default:    return .red
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Toplam")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                    Spacer()
                    Text("\(totalWatched)/\(totalAll)")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Text("(\(percent)%)")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(barColor)
                }
                GeometryReader { proxy in
                    Capsule()
                        .fill(barColor.opacity(0.20))
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(barColor)
                                .frame(width: max(0, proxy.size.width * fraction))
                                .animation(.easeInOut(duration: 0.3), value: fraction)
                        }
                }
                .frame(height: 10)
                if let target {
                    HStack {
                        Spacer()
                        Text("Hedef: \(target) • \(max(0, daysUntilExam)) gün")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(barColor)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            .padding(.bottom, 10)
        }
    }
}

private struct PlaylistRow: View {
    @EnvironmentObject var store: AppStore
    let playlist: VideoPlaylist
    let isSelected: Bool
    let onTap: () -> Void

    @State private var hovering = false

    private var progress: Double {
        guard !playlist.videos.isEmpty else { return 0 }
        return Double(playlist.videos.filter(\.watched).count) / Double(playlist.videos.count)
    }

    private var topicColor: Color {
        playlist.videos.first?.topicId.flatMap { tid in
            store.topics.first(where: { $0.id == tid })?.color
        } ?? .accentColor
    }

    private var topicName: String {
        playlist.videos.first?.topicId.flatMap { tid in
            store.topics.first(where: { $0.id == tid })?.name
        } ?? ""
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 3)
                .fill(topicColor)
                .frame(width: 5)

            VStack(alignment: .leading, spacing: 6) {
                if !topicName.isEmpty {
                    Text(topicName.uppercased())
                        .font(.system(size: 9, weight: .semibold))
                        .kerning(1.2)
                        .foregroundStyle(topicColor)
                }
                Text(playlist.name)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(Color.primary.opacity(isSelected ? 1.0 : 0.85))
                    .lineLimit(2)
                HStack(spacing: 4) {
                    Text("\(playlist.videos.filter(\.watched).count)/\(playlist.videos.count)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(progress * 100))%")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(topicColor)
                }
                GeometryReader { proxy in
                    Capsule()
                        .fill(topicColor.opacity(0.18))
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(topicColor)
                                .frame(width: max(0, proxy.size.width * progress))
                        }
                }
                .frame(height: 7)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(rowBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? topicColor.opacity(0.55) : Color.clear, lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .onHover { hovering = $0 }
        .animation(.easeInOut(duration: 0.12), value: isSelected)
        .animation(.easeInOut(duration: 0.12), value: hovering)
    }

    private var rowBackground: Color {
        if isSelected { return topicColor.opacity(0.16) }
        if hovering  { return Color.primary.opacity(0.05) }
        return Color.clear
    }
}

private struct PlaylistDetailPane: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var timer: PomodoroTimer
    let playlist: VideoPlaylist

    private var watchedCount: Int { playlist.videos.filter(\.watched).count }
    private var progress: Double {
        guard !playlist.videos.isEmpty else { return 0 }
        return Double(watchedCount) / Double(playlist.videos.count)
    }
    private var topicColor: Color {
        playlist.videos.first?.topicId.flatMap { tid in
            store.topics.first(where: { $0.id == tid })?.color
        } ?? .accentColor
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            videoList
        }
        .padding(16)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                // Warm accent stripe – uses the topic color for identity
                RoundedRectangle(cornerRadius: 3)
                    .fill(topicColor)
                    .frame(width: 4, height: 44)

                VStack(alignment: .leading, spacing: 3) {
                    Text(playlist.name)
                        .font(.system(size: 20, weight: .semibold, design: .serif))
                        .lineLimit(2)
                    if let firstTopicId = playlist.videos.first?.topicId,
                       let topic = store.topics.first(where: { $0.id == firstTopicId }) {
                        Text(topic.name.uppercased())
                            .font(.system(size: 10, weight: .semibold))
                            .kerning(1.4)
                            .foregroundStyle(topicColor)
                    }
                }
                Spacer(minLength: 12)

                if let next = playlist.videos.first(where: { !$0.watched }) {
                    Button {
                        open(next.url)
                        timer.startFocus(video: next, playlist: playlist)
                    } label: {
                        Label("Sıradakini Odakla", systemImage: "timer")
                    }
                    .controlSize(.large)
                    .buttonStyle(.borderedProminent)
                    .tint(topicColor)
                }
                Button {
                    open(playlist.url)
                } label: {
                    Image(systemName: "arrow.up.forward.square")
                }
                .buttonStyle(.plain)
                .help("YouTube'da aç")
                Button(role: .destructive) {
                    store.removePlaylist(playlist)
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Seriyi kaldır")
            }

            progressStrip
        }
    }

    private var progressStrip: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(watchedCount) / \(playlist.videos.count)")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(topicColor)
                    .monospacedDigit()
                Text("video izlendi")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(Int(progress * 100))%")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(topicColor)
                    .monospacedDigit()
            }
            GeometryReader { proxy in
                Capsule()
                    .fill(topicColor.opacity(0.15))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(topicColor)
                            .frame(width: max(0, proxy.size.width * progress))
                            .animation(.easeInOut(duration: 0.35), value: progress)
                    }
            }
            .frame(height: 10)
        }
    }

    private var videoList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(Array(playlist.videos.enumerated()), id: \.element.id) { idx, video in
                    VideoRow(index: idx + 1,
                             video: video,
                             playlist: playlist,
                             accent: topicColor)
                }
            }
        }
    }

    private func open(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        NSWorkspace.shared.open(url)
    }
}

private struct VideoRow: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var timer: PomodoroTimer
    let index: Int
    let video: VideoItem
    let playlist: VideoPlaylist
    let accent: Color

    @State private var hovering = false

    var body: some View {
        HStack(spacing: 12) {
            Button {
                store.toggleWatched(playlistId: playlist.id, videoId: video.id)
            } label: {
                Image(systemName: video.watched ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(video.watched ? Color(red: 0.24, green: 0.62, blue: 0.35) : Color.secondary.opacity(0.5))
            }
            .buttonStyle(.plain)

            Text(String(format: "%02d", index))
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(video.watched ? accent.opacity(0.7) : .secondary)
                .frame(width: 28, alignment: .trailing)

            Text(video.title)
                .font(.system(size: 13))
                .foregroundStyle(video.watched ? .secondary : .primary)
                .strikethrough(video.watched)
                .lineLimit(2)

            Spacer(minLength: 8)

            HStack(spacing: 10) {
                Button {
                    open(video.url)
                } label: {
                    Image(systemName: "play.circle")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Tarayıcıda aç")

                Button {
                    open(video.url)
                    timer.startFocus(video: video, playlist: playlist)
                } label: {
                    Image(systemName: "timer")
                        .foregroundStyle(accent)
                }
                .buttonStyle(.plain)
                .help("Odaklan (pomodoro başlat)")
            }
            .opacity(hovering ? 1 : 0.55)
            .animation(.easeInOut(duration: 0.15), value: hovering)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(hovering ? accent.opacity(0.06) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }

    private func open(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        NSWorkspace.shared.open(url)
    }
}

struct ContentUnavailable: View {
    let text: String
    var body: some View {
        VStack {
            Spacer()
            Image(systemName: "play.rectangle.on.rectangle")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(text)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
