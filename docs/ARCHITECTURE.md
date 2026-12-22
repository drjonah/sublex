# Sublex architecture

The SwiftUI app uses Observation for the main model. A native TabView owns Today and the Archive navigation stack. A native toolbar search field is shared by Archive and Lists. The flashcard session is a full-screen presentation. The widget extension reads a shared timeline without writing progress.

## Daily schedule

QueueEngine uses the configured local clock time to find a day boundary. It interleaves categories in proportion to available entries while preserving the relative order within each category. Queue order persists across launches. A category change affects future draws and leaves the assigned word in place.

A learned word leaves rotation. Legacy skipped IDs remain excluded for compatibility. At each missed boundary the unlearned word gets a dated missed entry and moves to the back. A later miss updates that date. Learning clears the missed entry. HistoryBank indexes the union by ID, while flashcard selection only uses learned IDs that resolve in the catalog.

The engine simulates every elapsed drop, so the word after a multi-day absence matches the widget forecast. The current streak resets after a missed day. Older progress files can omit the missed dates and best streak. On first load the app estimates the historical best using saved learning dates and the current daily time, preserving the recorded streak if it is longer.

## Storage and updates

Progress, lists and review records are separate JSON files in Application Support. JSONStore orders atomic writes on a serial background queue. Only an absent file starts fresh. Read or decode failure prevents saving over the original data. Preferences live in UserDefaults. A missing reminder preference on upgrade defers to existing authorization.

WordFeed loads bundled entries before cached additions. FeedSync fetches on activation when eligible, with a six-hour success interval and five-minute retry delay. It persists validated additions before the app queues their IDs. A failed fetch leaves local words available.

## Widgets and reminders

App and extension share `group.com.drjonah.sublex`. The app generates a rolling 30-day forecast. WidgetSnapshotStore also accepts the old single snapshot. At the end of the forecast the widget asks the user to reopen the app. A newly saved forecast requests a widget refresh. Widget URLs and reminder taps select Today.

NotificationManager serializes changes to pending requests and removes obsolete Sublex reminders. The schedule respects authorization, the app preference, quiet hours, the next daily boundary and a maximum of 60 pending reminders. Reopening refreshes the forecast. Frequency determines how many days of reminders fit.
