import SwiftUI

struct TimerView: View {
    @EnvironmentObject var timer: PomodoroTimer
    @EnvironmentObject var store: AppStore
    @State private var selectedPlaylistId: UUID?

    /// Derive the topic id from the picked playlist's first video's topic.
    /// (Seed data assigns the same topic to every video in a series.)
    private var topicIdForSelectedPlaylist: UUID? {
        guard let pid = selectedPlaylistId,
              let pl = store.playlists.first(where: { $0.id == pid }) else { return nil }
        return pl.videos.first?.topicId
    }

    var body: some View {
        ScrollView {
            timerColumn
        }
    }

    private var timerColumn: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 8)

            Text(timer.phase.title)
                .font(.system(size: 20, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)

            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.15), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: timer.progress)
                    .stroke(phaseColor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.25), value: timer.progress)

                VStack(spacing: 4) {
                    Text(timer.remainingText)
                        .font(.system(size: 56, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text("\(timer.completedFocusSessions) 🍅 bugün")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 220, height: 220)

            if let videoTitle = timer.currentVideoTitle {
                VStack(spacing: 4) {
                    Label("Şu an izleniyor", systemImage: "play.rectangle.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(videoTitle)
                        .font(.callout)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 360)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.10)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.accentColor.opacity(0.30)))
            } else {
                HStack(spacing: 12) {
                    Picker("Video Serisi", selection: $selectedPlaylistId) {
                        Text("Seri seçilmedi").tag(UUID?.none)
                        ForEach(store.playlists) { pl in
                            Text(pl.name).tag(Optional(pl.id))
                        }
                    }
                    .frame(maxWidth: 360)
                }
            }

            HStack(spacing: 12) {
                if timer.isRunning {
                    Button {
                        timer.pause()
                    } label: {
                        Label("Duraklat", systemImage: "pause.fill")
                    }
                    .keyboardShortcut(.space, modifiers: [])
                } else {
                    Button {
                        if timer.phase == .idle {
                            timer.startFocus(topicId: topicIdForSelectedPlaylist)
                        } else {
                            timer.resume()
                        }
                    } label: {
                        Label(timer.phase == .idle ? "Başla" : "Devam", systemImage: "play.fill")
                    }
                    .keyboardShortcut(.space, modifiers: [])
                }

                Button {
                    timer.skip()
                } label: {
                    Label("Atla", systemImage: "forward.end.fill")
                }
                .disabled(timer.phase == .idle)

                Button(role: .destructive) {
                    timer.reset()
                } label: {
                    Label("Sıfırla", systemImage: "arrow.counterclockwise")
                }
                .disabled(timer.phase == .idle && !timer.isRunning)
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)

            Spacer(minLength: 8)
        }
        .padding()
    }

    private var phaseColor: Color {
        switch timer.phase {
        case .focus: return .red
        case .shortBreak: return .green
        case .longBreak: return .blue
        case .idle: return .gray
        }
    }
}
