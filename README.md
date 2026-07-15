# KPSS Pomodoro

Native macOS Pomodoro + YouTube ders serisi takip uygulaması — KPSS Lisans hazırlığı için tasarlandı.

![KPSS Pomodoro](https://img.shields.io/badge/platform-macOS%2014%2B-blue) ![Swift](https://img.shields.io/badge/swift-6.3-orange) ![License](https://img.shields.io/badge/license-MIT-green)

## Özellikler

- **Pomodoro zamanlayıcı** — ayarlanabilir odak/mola süreleri, otomatik faz geçişi, menu bar mini görünüm
- **YouTube video serisi takibi** — playlist'ler seed'den yüklenir, her videoya tik ile "izlendi" işareti, master-detail görünüm
- **Sınav geri sayımı** — Çalış tabında sınava kalan gün + geçen dönem ilerlemesi
- **Günlük çalışma hedefi** — Saat cinsinden ayarlanabilir hedef, canlı ilerleme çubuğu
- **Haftalık heatmap** — Sınava kadar tüm haftalar, her kutu 24 saatlik dilim gösterir, çalışılan saatler yeşil
- **7 sentezlenmiş ses** — Zil, Zen, Chime, Dijital, Ahşap, Kristal, Gong (AVAudioEngine ile üretilir)
- **Warm Editorial paleti** — 8 ders için özenle seçilmiş jewel-tone renkler, dark mode uyumlu
- **Kalıcı yerleşim** — Sürüklenebilir 3 kolonlu düzen (Timer / Seri Listesi / Detay), pozisyonlar UserDefaults'a kaydedilir

## Kurulum

### DMG ile (kullanıcı için)

1. Releases veya `build/KPSS-Pomodoro-1.0.0.dmg`'yi indir
2. Çift tıkla → `KPSS Pomodoro`'yu Applications klasörüne sürükle
3. İlk açılışta Gatekeeper uyarısı çıkarsa Terminal'de:
   ```bash
   xattr -cr "/Applications/KPSS Pomodoro.app"
   ```
   Sonra Launchpad'ten aç.

### Kaynaktan build (geliştirici için)

Gereksinimler: macOS 14+, Xcode 15+ (Swift 6), Python 3, `yt-dlp` (opsiyonel — playlist güncelleme için).

```bash
git clone https://github.com/mahmali/kpss-pomodoro.git
cd kpss-pomodoro
scripts/build_app.sh    # .app bundle üretir (universal binary)
scripts/build_dmg.sh    # .dmg paketler
open "build/KPSS Pomodoro.app"
```

### Yeni playlist ekle

`scripts/playlists.txt`'yi düzenle (format: `<ders> | <seri-adı> | <playlist-url>`), sonra:

```bash
scripts/build_seed.py scripts/playlists.txt   # yt-dlp ile videoları çeker
scripts/build_app.sh && scripts/build_dmg.sh
```

## Mimari

- **SwiftUI** — Ana UI framework
- **Swift Package Manager** — Executable target + resource bundle
- **AVAudioEngine** — Sentezlenmiş ses üretimi
- **NSSplitViewController** — Kalıcı split view (SwiftUI wrapper: `PersistentHSplitView`)
- **UserDefaults + JSON dosya** — Ayarlar + oturum/playlist verileri
- **AppKit interop** — MenuBarExtra, NSSound, NSWorkspace

## Klasör yapısı

```
kpss-pomodoro/
├── Package.swift
├── Sources/KPSSPomodoro/
│   ├── KPSSPomodoroApp.swift        # @main app entry
│   ├── PomodoroTimer.swift          # Timer state + logic
│   ├── SoundLibrary.swift           # Sentezlenmiş sesler
│   ├── Models/                       # StudyTopic, PomodoroSession, VideoItem, AppStore, AppReset
│   ├── Views/                        # MainView, StudyView, TimerView, PlaylistView, StatsView, ...
│   └── Resources/
│       └── seed.json                 # Fabrika playlist verisi (build_seed.py ile üretilir)
├── App/
│   ├── Info.plist
│   └── KPSSPomodoro.entitlements
├── scripts/
│   ├── build_app.sh                  # .app oluştur
│   ├── build_dmg.sh                  # .dmg paketle
│   ├── make_icon.swift               # AppIcon üret
│   ├── build_seed.py                 # yt-dlp ile seed.json üret
│   └── playlists.txt                 # Playlist manifest
└── build/                            # (git-ignored except DMG)
```

## Ekran görüntüleri

_Şu an eklenmedi; katkıda bulunmak istersen PR aç._

## Katkı

Fork → branch → PR. Design principles: **Warm Editorial Focus** — jewel-tone palette, serif başlıklar, kart tabanlı bölümler, sürüklenebilir düzen.

## Lisans

MIT — [LICENSE](LICENSE)

## Yazar

**Muhammed Ali Akkaya** — KPSS Lisans 2026 hazırlığı sırasında yapıldı.

---

_KPSS'de başarılar!_
