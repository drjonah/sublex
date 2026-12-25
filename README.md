# Sublex

A monochrome word-of-the-day app for iPhone on iOS 17 and later. SwiftUI, WidgetKit, and local notifications. Progress and lists sync through iCloud when available. Flashcard records stay on the device.

<p align="center">
  <img src="docs/screenshots/iphone/today.png" width="31%" alt="Today shows ubiquitous, its pronunciation, definition and an example sentence">
  <img src="docs/screenshots/iphone/flashcard.png" width="31%" alt="A flashcard in dark mode reveals the meaning of silhouette">
  <img src="docs/screenshots/app-store/03-archive.png" width="31%" alt="Archive shows saved lists above the daily word history">
</p>

[Dynamic Island preview](docs/screenshots/iphone/dynamic-island.png) · [App Store screenshots](docs/screenshots/app-store/)

The app ships with 365 entries for offline use. Each day has one word. Missed words return later. Tap the flame to see the current and best streak. Archive holds history, search, personal lists, and flashcards.

Pronunciations use US English. Simple spelling puts the stressed syllable in capitals, as in **luh-KAH-nik**. Choose **Archive → Settings → Pronunciation → IPA** for the International Phonetic Alphabet.

- [Privacy Policy](https://drjonah.github.io/sublex/privacy.html)
- [Support](https://drjonah.github.io/sublex/support.html)
- [Source](https://github.com/drjonah/sublex)

## Build

Open `Sublex.xcodeproj` in Xcode 26 or later. The project definition lives in `project.yml`. After editing that file, regenerate with `xcodegen generate`.

The marketing version is **1.2**. The current build number is **4**.

For a simulator check:

```sh
xcodebuild -project Sublex.xcodeproj -scheme Sublex -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO test
```

See [device setup and testing](docs/REVIEW.md), [product behavior](docs/SPEC.md), and [architecture](docs/ARCHITECTURE.md).

## Word feed

The bundled catalog is `data/words.json`. GitHub Pages also serves a copy at [`docs/words.json`](docs/words.json) for `https://drjonah.github.io/sublex/words.json`. After changing the catalog, keep the Pages copy in sync:

```sh
scripts/sync-pages-feed.sh
scripts/sync-pages-feed.sh --check
```

Keep the first 365 IDs in order for the offline rotation. Schedule new words in advance with a unique `"date": "YYYY-MM-DD"` per entry. Everyone uses the Gregorian date of their latest local drop. Devices need to receive a new pin before that drop to show it offline.

The app tries Pages first, then the main-branch feed on GitHub. It retains the last valid download if both fail.

## GitHub Pages

Public pages live in `docs/` and are published from the `main` branch at [https://drjonah.github.io/sublex/](https://drjonah.github.io/sublex/). They include the landing page, privacy policy, support page, and word feed.
