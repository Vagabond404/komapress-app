# KomaPress

**Fast E-Ink Paper Manga, Comic & Book Reader** — built for Android phones & tablets with **Multi-Account support**, **Local CBZ/ZIP/EPUB reading**, and **Hybrid Server / Local Sync**.

## Screenshots (Android Tablet)

| Home & Dashboard | Library Grid | Series Detail |
| :---: | :---: | :---: |
| <img src="screenshots/tablet_home.jpg" width="260" alt="Tablet Home" /> | <img src="screenshots/tablet_library.jpg" width="260" alt="Tablet Library" /> | <img src="screenshots/tablet_series.jpg" width="260" alt="Tablet Series Detail" /> |

| Reader (Portrait HUD) | Reader (Landscape 2-Page Spread) |
| :---: | :---: |
| <img src="screenshots/tablet_reader_hud.jpg" width="260" alt="Tablet Reader HUD" /> | <img src="screenshots/tablet_reader_spread.jpg" width="420" alt="Tablet 2-Page Spread" /> |

| Login & Local Mode | Settings & Reading Heatmap |
| :---: | :---: |
| <img src="screenshots/tablet_login.jpg" width="260" alt="Tablet Login" /> | <img src="screenshots/tablet_settings.jpg" width="260" alt="Tablet Settings" /> |

## Features
- **Authentic E-Ink Paper UI** — Crisp Carta off-white (`#F9F8F5`) with adjustable Paper Warmth Slider (`0%`–`100%`), E-Ink Night Mode (`#161615` + optional page inversion), E-Ink Contrast/Gamma tuning, and Zero-Flash page turns.
- **Multi-Account & Local-Only Profiles** — Switch in 1 tap between multiple KomaPress/Kavita servers, user accounts, or a 100% offline **Local Reader** profile with isolated progress and caches.
- **Local CBZ / ZIP / EPUB Reader** — Import `.cbz`, `.zip`, `.epub` files or entire folders directly from device storage with background isolate extraction, SQLite indexing, and an inline metadata editor.
- **Hybrid Server & Local Sync** — Sync reading progress & bookmarks to your KomaPress/Kavita server, or export/import a portable `.json` sync bundle between devices.
- **Optimized Tablet & Phone Reader** — Manga RTL, Book LTR, Webtoon vertical, 2-page spread (with Auto Wide-Spread), Koma Zoom / Loupe, auto-crop white margins, hardware volume key navigation, memory-capped image decoding (`cacheWidth`), 500 MB LRU disk cache, and auto-download next volume at 80%.
- **Notes, Quotes & Reading Analytics** — Save reading notes & quotes, track daily pages/streak with a 12-week reading heatmap, and pin the Android Home Widget.
- **Bilingual UI** — English (default) & French (`EN / FR` switcher).

## Build from Source
```bash
flutter create --platforms=android --org com.angelvisionlabs --project-name komapress .
python3 scripts/configure_platforms.py
flutter pub get
flutter build apk --release --target-platform android-arm64
```
