# Sublex morning review

A practical walkthrough of what is on `developer` after M1–M4, and how to run it on your iPhone.

## What shipped

**M1 — Today.** XcodeGen scaffold, bundled `data/words.json`, personal queue with learn / skip / streak / missed-day recycling, Today screen in Light and Dark, Share.

**M2 — Archive and Settings.** Today + Archive tabs, searchable History, custom lists with share/copy, Settings for appearance, drop time, word mix, nudge intensity, quiet hours, and widget display. Feed expanded to 67 words.

**M3 — Widget and nudges.** Home Screen widget (`SublexWidgetExtension`) in Small and Medium, App Group snapshot store, local notification drop + follow-ups that stop when you tap **I know this word**, Quiet Hours, and a 5-second test nudge in Settings.

**M4 — Icon, chrome, review, and polish.** App icon from the supplied `S.` master (Light, Dark, Tinted). Floating Liquid Glass `Today | Archive` switcher with a morphing Archive search orb and filter chips. Offline pronunciation. Flashcard review of learned words. `See all` lists. Lock Screen widgets. Redesigned Settings with a version footer and Debug seed/reset.

## Module map

| Area | Where |
| --- | --- |
| Queue, words, settings models | `Sublex/Models/` |
| Bundled feed + GitHub sync | `Sublex/FeedSync/`, `data/words.json` |
| Persistence, App Group snapshot | `Sublex/Store/` |
| Screens | `Sublex/Views/` |
| Colors and type | `Sublex/Theme/` (`SublexTheme`) |
| Offline pronunciation | `Sublex/Speech/` |
| Review session + history search | `Sublex/Models/ReviewSession.swift`, `HistoryBank.swift` |
| Nudge math + `UNUserNotificationCenter` | `Sublex/Notifications/` |
| Widget UI | `SublexWidget/` |
| Unit tests | `SublexTests/` |
| Project source of truth | `project.yml` (`xcodegen generate`) |
| M4 plan | `docs/M4_PLAN.md` |

## Open and run on iPhone

1. On a Mac with Xcode 15+, open `Sublex.xcodeproj` (not a folder of Swift files).
2. Select the **Sublex** target → **Signing & Capabilities**. Pick your Apple Developer Team. Repeat for **SublexWidgetExtension**.
3. Confirm both targets list App Group `group.com.drjonah.sublex`. If Xcode shows a warning, enable the group and let it register on the team.
4. Plug in the iPhone, trust the computer, pick the device as the run destination, press Run.
5. If iOS asks, allow notifications.

Unsigned Simulator builds still launch: the widget store falls back to `UserDefaults.standard` when the App Group container is missing. The Home Screen widget on a real phone needs the App Group and a signed build.

## Test notifications tomorrow

1. Open **Archive → Settings**.
2. Under **NUDGES**, check **Notifications**. If it says **Not enabled**, tap **Enable notifications** and allow the prompt.
3. Tap **Send test nudge (5s)**. Lock the phone or leave Settings. A banner should arrive in about five seconds: *Still waiting on today's word…*
4. Intensity **Gentle** is the morning drop only. **Normal** adds follow-ups about 3h and 7h later. **Relentless** repeats every 2h. Nothing is scheduled inside Quiet Hours (default 10:00 PM – 7:00 AM).
5. On Today, tap **I know this word**. Remaining nudges for that word stop.

Drop time, intensity, and quiet hours reschedule as soon as you change them, and again when the app returns to the foreground.

## Review, search, and pronunciation

On Archive, tap **Review learned words** for a five-card session. Tap the card or **Reveal definition**, then **Forgot** or **Got it**. Forgot puts the word back in the same session and raises its later priority.

The bottom **Today | Archive** capsule is the only glass chrome. On Archive, the circular search button opens a bottom search field and chips: All, Noun, Verb, Adj, Culture, This week, This month. Search matches the word, definition, part of speech, and dates such as `Dec` or `December`. Tap **Archive** again to jump back to the top.

The speaker beside the phonetic line reads the word with the on-device US English voice. It works offline.

On a Debug build, Settings → **Developer** → **Seed 2 weeks of demo history** fills Archive, search, and review. **Reset local data** clears progress, lists, and review records.

## Add the widget

Long-press the Home Screen → **+** → **Sublex**. Choose Small or Medium. Settings → Widget → Display switches **Word + Definition** vs **Word only**. The gray dot means today's word is still unlearned. Tapping the widget opens Sublex.

Lock Screen: long-press the Lock Screen → **Customize** → add **Sublex**. Rectangular shows the word and a short definition. Inline shows the word only.

## Add or edit words

Edit `data/words.json`. Each entry needs a unique `id`, `word`, `phonetic`, `partOfSpeech`, `category` (`vocab` or `culture`), `definition`, `example`, and at least one `links` item with `title` and `https` `url`. Culture rows use `"partOfSpeech": "CULTURE"`.

The app bundles this file, so a new build picks up edits immediately. After the file is on `main`, existing installs can also pick up appended words on the next throttled GitHub sync. Keep IDs stable so learned history still matches.

Regenerate the Xcode project after `project.yml` changes:

```bash
xcodegen generate
```

Simulator compile check:

```bash
xcodebuild -scheme Sublex -destination 'platform=iOS Simulator,name=iPhone 17' -configuration Debug CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Sublex.xcodeproj -target SublexWidgetExtension -destination 'platform=iOS Simulator,name=iPhone 17' -configuration Debug CODE_SIGNING_ALLOWED=NO build
xcodebuild -scheme Sublex -destination 'platform=iOS Simulator,name=iPhone 17' -configuration Debug CODE_SIGNING_ALLOWED=NO test
```

M4 Simulator captures: `docs/screenshots/today-m4.png`, `archive-m4.png`, `archive-search-m4.png`, `review-m4.png`, `settings-m4.png`. Launch arguments `-screenshotToday`, `-screenshotArchive`, `-screenshotArchiveSearch`, `-screenshotReview`, and `-screenshotSettings` load two weeks of demo history in Light appearance.
