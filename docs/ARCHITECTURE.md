# Sublex architecture

The SwiftUI app uses Observation for the main model. A native TabView owns Today and the Archive navigation stack. A native toolbar search field is shared by Archive and Lists. The flashcard session is a full-screen presentation. The widget extension reads a shared timeline without writing progress.

## Daily schedule

QueueEngine uses the configured local drop time and Gregorian date. A feed date pin wins. Otherwise, days since 1970-01-01 index the original 365 entries in file order. Preferences and personal history never shift the schedule.

A recurring word needs fresh daily credit while its original learning date stays in Archive. An unlearned word gets a dated missed entry until learned. HistoryBank indexes the union by ID, while flashcard selection only uses learned IDs that resolve in the catalog.

The engine simulates every elapsed drop, so the word after a multi-day absence matches the widget forecast. The current streak resets after a missed day. Credit synced from another device before the local drop applies when that date drops. After a time zone change the app keeps the assigned Gregorian date and recomputes the streak from credited dates. Older progress files can omit the missed dates and best streak. On first load the app estimates the historical best using saved learning dates and the current daily time, preserving the recorded streak if it is longer.

## Storage and updates

Progress, lists and review records are separate JSON files in Application Support. JSONStore orders atomic writes on a serial background queue. Only an absent file starts fresh. Read or decode failure prevents saving over the original data. Preferences live in UserDefaults. A missing reminder preference on upgrade defers to existing authorization.

WordFeed loads bundled entries before cached additions. FeedSync fetches on activation when eligible, with a six-hour success interval and five-minute retry delay. It persists validated additions before the app queues their IDs. A failed fetch leaves local words available.

## Widgets and reminders

App and extension share `group.com.drjonah.sublex`. The app generates a rolling 30-day forecast. WidgetSnapshotStore also accepts the old single snapshot. At the end of the forecast the widget asks the user to reopen the app. A newly saved forecast requests a widget refresh. Widget URLs and reminder taps select Today.

NotificationManager serializes changes to pending requests and removes obsolete Sublex reminders. The schedule respects authorization, the app preference, quiet hours, the next daily boundary and a maximum of 60 pending reminders. Reopening refreshes the forecast. Frequency determines how many days of reminders fit.

## Private iCloud sync

Only the signed iPhone app uses CloudKit. The simulator, test host, screenshot fixtures and widget stay local. The app binds local progress to the first available iCloud user record ID. Sync pauses if a different account signs in, keeping local files intact.

Game Center reporting stays behind `GameCenterReporting`. The live manager authenticates with `GKLocalPlayer` on activation, holds any sign-in screen GameKit supplies until the user taps Achievements, and leaves `GKAccessPoint` inactive. Simulator tests inject a mock and do not call GameKit. Achievement identifiers live in `SublexAchievement` and must match App Store Connect. Perfect five-card review counts persist on `QueueState` as an optional field so older progress files still decode. Review ratings and that count stay local.

The app reads and saves one record in the default zone of the private database in `iCloud.app.sublex.Sublex`. The record type is `SublexSnapshot`, the record name is `snapshot-v1`, and the fields are `version` (Int64, currently 1) and `payload` (Asset containing a JSON-encoded CloudUserState). Before release, provision the app and container, create both fields in Development and deploy this schema to Production. No query indexes are needed.

Saving the fetched record preserves its change tag. A conflict triggers a fresh read and merge. Other errors leave local data intact. Daily credits are Gregorian dates, separate from the first time a word was learned. List removals and per-word edits carry timestamps so offline copies can reconcile. The app stores list deletion dates in the same local file as the lists. Review ratings and preferences stay local.
