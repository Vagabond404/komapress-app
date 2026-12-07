# KomaPress

**Fast E-Ink Paper Manga, Comic & Book Reader** — built for Android phones & tablets with **Multi-Account support**, **Local CBZ/ZIP reading**, and **Hybrid Server / Local Sync**.

## Features
- **Authentic E-Ink Paper UI** — Crisp Carta off-white (`#F9F8F5`) with adjustable Paper Warmth Slider (`0%`–`100%`) and E-Ink Night Mode (`#161615` + optional page inversion).
- **Multi-Account & Local-Only Profiles** — Switch in 1 tap between multiple KomaPress/Kavita servers, user accounts, or a 100% offline **Local Reader** profile with isolated progress and caches.
- **Local CBZ / ZIP Reader** — Import `.cbz` / `.zip` archives directly from device storage with background isolate extraction and SQLite indexing.
- **Hybrid Server & Local Sync** — Sync reading progress & bookmarks to your KomaPress/Kavita server, or export/import a portable `.json` sync bundle between devices.
- **Optimized Fast Reader** — Manga RTL, Book LTR, Webtoon vertical, 2-page spread (tablet), auto-crop white margins, memory-capped image decoding (`cacheWidth`), 500 MB LRU disk cache, and auto-download next volume at 80%.
- **Bilingual UI** — English (default) & French (`EN / FR` switcher).

## Build from Source
```bash
flutter create --platforms=android --org com.angelvisionlabs --project-name komapress .
python3 scripts/configure_platforms.py
flutter pub get
flutter build apk --release --target-platform android-arm64
```
