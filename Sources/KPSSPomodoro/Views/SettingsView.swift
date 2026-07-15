import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var timer: PomodoroTimer
    @EnvironmentObject var store: AppStore
    @AppStorage("examDate") private var examTimestamp: Double = ExamDate.defaultTimestamp
    @AppStorage(DailyGoal.storageKey) private var dailyGoalMinutes: Int = DailyGoal.defaultMinutes

    @State private var showResetConfirm = false
    @State private var resetToast: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                pageHeader

                examAndGoalSection
                timerSection
                soundSection
                notificationSection
                automationSection
                layoutSection
                dangerZoneSection
                aboutSection
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 40)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .bottom) {
            if let toast = resetToast {
                Text(toast)
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 0.24, green: 0.62, blue: 0.35)))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .confirmationDialog(
            "Uygulamayı sıfırlamak istediğine emin misin?",
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button("Sıfırla ve Devam Et", role: .destructive) { performFullReset() }
            Button("Vazgeç", role: .cancel) { }
        } message: {
            Text("İzlediğin videolar, kaydedilen pomodoro seansları ve tüm ayarların silinecek. Video serileri yeniden başlangıç durumuna dönecek. Bu işlem geri alınamaz.")
        }
    }

    // MARK: - Header

    private var pageHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Ayarlar")
                .font(.system(size: 34, weight: .bold, design: .serif))
            Text("Zamanlayıcı, ses, otomasyon ve daha fazlasını buradan yönet.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
        .padding(.bottom, 4)
    }

    // MARK: - Sections

    private var examAndGoalSection: some View {
        SettingsCard(icon: "graduationcap.fill",
                     tint: Color(hex: "#3B4F94")!,
                     title: "Sınav & Günlük Hedef",
                     subtitle: "Hedef tarih ve günlük çalışma süresi") {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("KPSS Tarihi")
                        .font(.system(size: 14, weight: .medium))
                    Spacer()
                    DatePicker("", selection: Binding(
                                get: { Date(timeIntervalSince1970: examTimestamp) },
                                set: { examTimestamp = $0.timeIntervalSince1970 }),
                               displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                }

                fineDivider

                DurationField("Günlük çalışma hedefi",
                              minutes: $dailyGoalMinutes,
                              in: 15...720,
                              step: 15,
                              presetsHours: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
                              tint: Color(hex: "#3B4F94")!)
            }
        }
    }

    private var timerSection: some View {
        SettingsCard(icon: "timer",
                     tint: Color(hex: "#B4453D")!,
                     title: "Zamanlayıcı Süreleri",
                     subtitle: "Pomodoro faz uzunlukları") {
            VStack(alignment: .leading, spacing: 14) {
                NumberField("Odak süresi",
                            value: Binding(get: { timer.focusMinutes },
                                           set: { timer.focusMinutes = $0 }),
                            in: 5...90,
                            step: 5,
                            unit: "dk",
                            presets: [25, 30, 45, 50],
                            tint: Color(hex: "#B4453D")!)

                fineDivider

                NumberField("Kısa mola",
                            value: Binding(get: { timer.shortBreakMinutes },
                                           set: { timer.shortBreakMinutes = $0 }),
                            in: 1...30,
                            step: 1,
                            unit: "dk",
                            presets: [3, 5, 10, 15],
                            tint: Color(hex: "#4E7548")!)

                fineDivider

                NumberField("Uzun mola",
                            value: Binding(get: { timer.longBreakMinutes },
                                           set: { timer.longBreakMinutes = $0 }),
                            in: 5...60,
                            step: 5,
                            unit: "dk",
                            presets: [10, 15, 20, 30],
                            tint: Color(hex: "#7A4A78")!)

                fineDivider

                NumberField("Uzun mola öncesi tur",
                            value: Binding(get: { timer.sessionsUntilLongBreak },
                                           set: { timer.sessionsUntilLongBreak = $0 }),
                            in: 2...8,
                            step: 1,
                            unit: "tur",
                            presets: [3, 4, 5],
                            tint: Color(hex: "#C48A3D")!)
            }
        }
    }

    private var soundSection: some View {
        SettingsCard(icon: "speaker.wave.2.fill",
                     tint: Color(hex: "#C56B4A")!,
                     title: "Ses",
                     subtitle: "Uyarı sesi ve seviye") {
            VStack(alignment: .leading, spacing: 14) {
                Toggle(isOn: Binding(get: { timer.soundEnabled },
                                     set: { timer.soundEnabled = $0 })) {
                    Text("Ses çal")
                        .font(.system(size: 14, weight: .medium))
                }
                .toggleStyle(.switch)

                fineDivider

                HStack(spacing: 10) {
                    Text("Uyarı sesi")
                        .font(.system(size: 14, weight: .medium))
                    Spacer()
                    Picker("", selection: Binding(get: { timer.soundName },
                                                  set: { timer.soundName = $0 })) {
                        Section("Sentezlenmiş") {
                            ForEach(SoundLibrary.customSounds, id: \.self) { Text($0).tag($0) }
                        }
                        Section("Sistem") {
                            ForEach(SoundLibrary.systemSounds, id: \.self) { Text($0).tag($0) }
                        }
                    }
                    .labelsHidden()
                    .frame(width: 170)
                    .disabled(!timer.soundEnabled)

                    Button {
                        timer.previewSound()
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#C56B4A")!)
                            .frame(width: 32, height: 28)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Color(hex: "#C56B4A")!.opacity(0.15)))
                    }
                    .buttonStyle(.plain)
                    .help("Dinle")
                    .disabled(!timer.soundEnabled)
                }

                fineDivider

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Ses seviyesi")
                            .font(.system(size: 14, weight: .medium))
                        Spacer()
                        Text("\(Int(timer.soundVolume * 100))%")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 8) {
                        Image(systemName: "speaker.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Slider(value: Binding(get: { Double(timer.soundVolume) },
                                              set: { timer.soundVolume = Float($0) }),
                               in: 0.0...1.0)
                            .tint(Color(hex: "#C56B4A")!)
                        Image(systemName: "speaker.wave.3.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(!timer.soundEnabled)
            }
        }
    }

    private var notificationSection: some View {
        SettingsCard(icon: "bell.fill",
                     tint: Color(hex: "#C48A3D")!,
                     title: "Bildirim",
                     subtitle: "macOS bildirim merkezi") {
            Toggle(isOn: Binding(get: { timer.notificationsEnabled },
                                 set: { timer.notificationsEnabled = $0 })) {
                Text("Bildirimleri göster")
                    .font(.system(size: 14, weight: .medium))
            }
            .toggleStyle(.switch)
        }
    }

    private var automationSection: some View {
        SettingsCard(icon: "wand.and.stars",
                     tint: Color(hex: "#7A4A78")!,
                     title: "Otomasyon",
                     subtitle: "Uygulamanın senin yerine yapacağı işler") {
            VStack(alignment: .leading, spacing: 14) {
                automationToggle(
                    title: "Faz bitince sonrakini otomatik başlat",
                    hint: "Kapalıysa odak → mola geçişinde “Başla”ya basman gerekir.",
                    isOn: Binding(get: { timer.autoStartNextPhase },
                                  set: { timer.autoStartNextPhase = $0 })
                )
                fineDivider
                automationToggle(
                    title: "Odak bitince aktif videoyu izlendi işaretle",
                    hint: "Bir seriden ⏱ ile başlattığın odak tamamlanınca video yeşil tik alır.",
                    isOn: Binding(get: { timer.autoMarkVideoWatched },
                                  set: { timer.autoMarkVideoWatched = $0 })
                )
            }
        }
    }

    private func automationToggle(title: String, hint: String, isOn: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: isOn) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
            }
            .toggleStyle(.switch)
            Text(hint)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var layoutSection: some View {
        SettingsCard(icon: "rectangle.split.3x1",
                     tint: Color(hex: "#207A6F")!,
                     title: "Yerleşim",
                     subtitle: "Kolon genişlikleri") {
            VStack(alignment: .leading, spacing: 10) {
                Button {
                    PersistentHSplitViewReset.resetAll(autosaveNames: [
                        "study.outer",
                        "playlist.inner"
                    ])
                    showToast("Kolon yerleşimi başlangıca döndü")
                } label: {
                    Label("Kolon Yerleşimini Sıfırla", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 13, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)

                Text("Timer / Seri Listesi / Seri Detayı kolonlarını başlangıç genişliklerine döndürür.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var dangerZoneSection: some View {
        SettingsCard(icon: "exclamationmark.triangle.fill",
                     tint: .red,
                     title: "Tehlikeli Bölge",
                     subtitle: "Geri alınamaz işlem",
                     borderTint: .red) {
            VStack(alignment: .leading, spacing: 10) {
                Button(role: .destructive) {
                    showResetConfirm = true
                } label: {
                    Label("Uygulamayı Sıfırla", systemImage: "trash")
                        .font(.system(size: 13, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .controlSize(.regular)

                Text("Tüm ayarları, izlenen videoları ve çalışma seanslarını siler. Video serileri başlangıç durumuna döner. Bu işlem geri alınamaz.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var aboutSection: some View {
        SettingsCard(icon: "info.circle.fill",
                     tint: .accentColor,
                     title: "Hakkında",
                     subtitle: nil) {
            VStack(alignment: .leading, spacing: 8) {
                Text("KPSS Pomodoro")
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                Text("Lisans hazırlığı için odaklı çalışma ve video serisi takip aracı.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)

                fineDivider

                HStack(spacing: 8) {
                    Image(systemName: "person.crop.circle.fill")
                        .foregroundStyle(.secondary)
                    Text("Yapan").foregroundStyle(.secondary)
                    Text("Muhammed Ali Akkaya").fontWeight(.semibold)
                }
                .font(.system(size: 13))

                HStack(spacing: 8) {
                    Image(systemName: "keyboard")
                        .foregroundStyle(.secondary)
                    Text("Kısayol").foregroundStyle(.secondary)
                    Text("Space").fontWeight(.semibold)
                    Text("— başlat / duraklat").foregroundStyle(.secondary)
                }
                .font(.system(size: 12))
            }
        }
    }

    // MARK: - Helpers

    private var fineDivider: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.06))
            .frame(height: 1)
    }

    private func performFullReset() {
        AppReset.clearUserDefaults()
        store.resetAll()
        PersistentHSplitViewReset.resetAll(autosaveNames: [
            "study.outer",
            "playlist.inner"
        ])
        showToast("Uygulama sıfırlandı")
    }

    private func showToast(_ text: String) {
        withAnimation(.easeInOut(duration: 0.2)) { resetToast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            withAnimation(.easeInOut(duration: 0.3)) { resetToast = nil }
        }
    }
}

// MARK: - Section card

private struct SettingsCard<Content: View>: View {
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String?
    var borderTint: Color? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(tint.opacity(0.16))
                        .frame(width: 34, height: 34)
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 17, weight: .semibold, design: .serif))
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()
            }

            content
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(borderTint ?? Color.primary.opacity(0.08),
                        lineWidth: borderTint == nil ? 1 : 1.5)
        )
        .shadow(color: .black.opacity(0.03), radius: 8, y: 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
