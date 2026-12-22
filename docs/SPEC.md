# Sublex

Sublex is a minimalist, monochrome iOS word-of-the-day app built in native SwiftUI + WidgetKit (`drjonah/sublex`). No backend, no accounts, no ads, no bloat.

## Core Design & Aesthetic
- Strictly monochrome editorial UI: pure white background with black text (Light), pure black with white text (Dark), plus System mode.
- Refined serif typography for words and titles, clean sans-serif for definitions and controls, generous whitespace, subtle tasteful animations and haptics.
- Simple 2-tab navigation: **Today** and **Archive**.

## v1 Feature Requirements
1. **Today Screen**
   - Displays one word a day: date, word, phonetic pronunciation, part of speech (or `CULTURE` tag), definition, example sentence, and external links (Merriam-Webster & Oxford for classic vocab; curated YouTube video / Wikipedia / primary source for pop-culture & modern terms).
   - **I know this word:** marks today's word learned, logs it into History with today's date, updates streak, cancels remaining nudges for the day, and updates the widget.
   - **Already know it · Skip:** marks the word skipped (out of rotation) and immediately pulls the next unseen word from the personal queue as today's word.
   - **Bookmark to List:** one-tap icon to add/remove the word in any custom list.
   - **Share / Copy:** native iOS share sheet to copy or text the word, definition, example, and source link.

2. **Archive (History + Custom Lists)**
   - **Custom Lists:** create, rename, delete named word bundles (e.g. *Jonah's Favorites*, *Megan's Favorites*), browse words inside a list, and share/copy a list as formatted text.
   - **History Bank:** chronological log of learned words stamped with the date learned, instant local search by word or definition, tap any row to reopen the full word card and links.

3. **Zero-Backend Word Feed & Personal Queue**
   - Single static `words.json` hosted in this GitHub repo (fetched via raw GitHub URL) + a bundled starter pack (60–90 curated words) so the app works 100% offline on day one.
   - Silent throttled sync on app open appends new words locally without touching user progress.
   - **Personal queue:** tracks unseen, learned, and skipped IDs locally.
   - **Missed day behavior:** at the next daily drop time, today's word flips to a fresh word and the unlearned word is recycled back into the unseen queue (spaced out so it doesn't reappear the next day).

4. **Persistent Local Notifications**
   - Uses `UNUserNotificationCenter` (no push server).
   - Fires at the user's daily drop time, then repeats based on chosen **Nudge Intensity** (Gentle: 1/day; Normal: morning + evening; Relentless: every ~3 hours) until the user taps **I know this word**.
   - Strictly respects **Quiet Hours** (default 10:00 PM – 7:00 AM).

5. **Home Screen Widget (WidgetKit)**
   - Medium (and optional Small) widget via a shared App Group container.
   - Displays today's word, definition (or word-only per setting), and a subtle unlearned dot indicator. Tapping opens straight to the Today screen.

6. **Settings**
   - Appearance: Light / Dark / System.
   - Daily drop time (default 7:00 AM).
   - Word mix: Vocab only / Culture only / Vocab + Culture.
   - Nudge intensity (Gentle / Normal / Relentless) + Quiet Hours.
   - Widget display: Word + Definition vs. Word only.

## Architecture & Constraints
- Modular, configurable codebase so screens and features can be rearranged easily later: clean separation between `Models`, `FeedSync`, `Store` (local persistence + App Group), `Notifications`, `Views`, and `Widget`.
- Manage the Xcode project with **XcodeGen (`project.yml`)** to avoid `.pbxproj` churn.
- Every milestone should compile with `xcodebuild`, pass `XCTest` unit tests, and verify UI on the iOS Simulator.
- **v1 non-goals:** no login/accounts, no server/database, no subscriptions/ads, no quizzes/games.

## Planned Milestones
- **M1:** XcodeGen scaffold, starter `words.json`, personal queue + missed-day recycling, Today screen (Light/Dark), Learn / Skip / Share actions, and unit tests.
- **M2:** Archive screen (searchable History by date + Custom Lists with share/copy) and Settings.
- **M3:** WidgetKit Home Screen widget (App Group shared store) and persistent local notification nudges with Quiet Hours.
- **M4:** App icon, Liquid Glass bottom switcher and Archive search, offline pronunciation, flashcard review, All Lists, Lock Screen widgets, redesigned Settings, and a typography audit. See `docs/M4_PLAN.md`.
