import SwiftUI
import AppKit

struct MenuBarView: View {
    @EnvironmentObject var timer: PomodoroTimer
    @EnvironmentObject var store: AppStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: timer.phase.iconName)
                Text(timer.phase.title).bold()
                Spacer()
                Text(timer.remainingText)
                    .font(.system(.title3, design: .rounded))
                    .monospacedDigit()
            }

            if let videoTitle = timer.currentVideoTitle {
                HStack(spacing: 4) {
                    Image(systemName: "play.rectangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                    Text(videoTitle)
                        .font(.caption)
                        .lineLimit(2)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 8) {
                if timer.isRunning {
                    Button {
                        timer.pause()
                    } label: {
                        Label("Duraklat", systemImage: "pause.fill")
                    }
                } else {
                    Button {
                        if timer.phase == .idle {
                            timer.startFocus(topicId: nil)
                        } else {
                            timer.resume()
                        }
                    } label: {
                        Label("Başla", systemImage: "play.fill")
                    }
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
            }

            Divider()

            HStack {
                Text("Bugün: \(store.minutesToday()) dk")
                Spacer()
                Text("\(timer.completedFocusSessions) 🍅")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Divider()

            Button {
                NSApp.activate(ignoringOtherApps: true)
                for w in NSApp.windows where w.canBecomeMain {
                    w.makeKeyAndOrderFront(nil)
                }
            } label: {
                Label("Uygulamayı Aç", systemImage: "macwindow")
            }

            Button(role: .destructive) {
                NSApp.terminate(nil)
            } label: {
                Label("Çık", systemImage: "power")
            }
        }
        .padding(12)
        .frame(width: 280)
    }
}
