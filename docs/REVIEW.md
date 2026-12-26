# Running Sublex 1.2

Open `Sublex.xcodeproj` in Xcode 26 or later. For an iPhone, select your signing team for both Sublex and SublexWidgetExtension. Verify both targets have access to the App Group `group.com.drjonah.sublex`. A simulator build without a shared container cannot verify cross-process widget data.

## Local checks

Choose an installed simulator from `xcrun simctl list devices available`. For example, on a Mac with an iPhone 17 simulator run

```sh
xcodebuild -project Sublex.xcodeproj -scheme Sublex -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO test
```

The normal scheme starts on Today. For isolated Debug previews enable one of `-screenshotToday`, `-screenshotArchive`, `-screenshotArchiveSearch`, `-screenshotSettings` or `-screenshotReview`. Add `-dark` for dark appearance, `-theme midnight` (or any other theme) for its colors, `-ipa` for IPA or `-revealed` to show the back of a flashcard. The fixtures use temporary files and separate defaults, with feed sync, widget publication to the shared container and reminder scheduling disconnected. Remove the flags to return to regular data.

## Device walkthrough

1. Verify a first launch works offline without a permission prompt. Compare Today on two devices after the same local drop, then mark it learned. Reopen to confirm it stayed learned.
2. Tap the flame for both streaks. Leave a word unlearned through a daily change. Check History for a missed entry and confirm the streak reset. Check the learned-only flashcard selection.
3. In Archive, search by month, part of speech, definition and word. Try the Missed filter. Open a word, save it in two lists, remove it from one and verify the bookmark stays filled. Search for a word and a fragment of its definition within a list. Verify clearing the search restores all entries. Check list deletion.
4. Tap the stacked cards. Drag the card in circles, straight up and straight down, and confirm it follows and returns without a rating. Throw it diagonally past halfway and confirm it leaves at that angle. Hold it without moving and confirm it does not reveal. At a large text size, scroll a long card, then tap and hold to pick it up. Swipe right past halfway without revealing. Tap the next card to reveal, then swipe left past halfway for Again. Verify the rating actions with VoiceOver. A missed card returns once. Verify completion and close.
5. In Settings, turn on Notifications. With the daily time a few minutes ahead and outside quiet hours, lock the phone. Compare the alert with Today and both widgets. Learn the word and confirm later alerts for that day stop. Deny permission and check the link to system settings.
6. Check Home Screen small and medium and Lock Screen inline and rectangular. Toggle definition visibility. Open a widget while Archive is active and confirm Today appears.
7. In Settings → Theme, try each color in System, Light and Dark. Check Today, Archive, flashcards, the save sheet and Settings, then both Home Screen widget sizes and a pinned word. With Midnight and System, change the iPhone between light and dark and confirm the blue changes. After each color, confirm one iOS notice appears and the Home Screen icon matches, including going back to Mono. Restart Sublex and confirm no second notice appears. Repeat navigation in light and dark with larger text and Reduce Motion. Check on a smaller screen that the actions remain reachable by scrolling.
8. In Archive → Settings → Pronunciation, switch between Simple and IPA. Compare Today, Archive details, flashcards and shared text. Relaunch and check that the choice persists. At large text sizes the pronunciation should wrap without losing the part of speech.
9. On a signed device with Game Center enabled for the App ID, open Archive → Settings while signed in. Confirm Achievements opens Apple’s list. Learn words and finish a 5/5 flashcard session with no Again ratings, then check that matching achievements update. Sign out of Game Center in iOS Settings and reopen Sublex. Confirm nothing asks for sign-in until you tap Achievements, which opens Apple’s sign-in screen or explains where to sign in.
10. On Today, confirm the pin is an outline and nothing is on the Lock Screen. Tap the pin and confirm the word appears there and in the collapsed Dynamic Island, and that a long word leaves the Wi-Fi and battery icons visible. Mark the word learned and confirm it stays pinned, including after reopening Sublex. Tap the pin to remove the word. Pin it again, swipe it off the Lock Screen, return to Sublex and confirm the pin is an outline. Pin it once more, turn off Pin words in Settings and confirm the word leaves. Tap the pin, choose Turn On and Pin, and confirm the word returns and the toggle is on. After the next drop, open Sublex and confirm the old word is gone and the new one is unpinned. Turn off Live Activities for Sublex in iOS Settings and confirm the pin and Settings explain this.
11. With iCloud signed in on two devices, learn a word on one, then open Sublex on the other and confirm it appears. In Settings, iCloud Sync should read On. Sign out of iCloud and confirm it reads Unavailable with a note.

## Extending the catalog

Keep the first 365 IDs in order. Give each new entry a unique future `date` in YYYY-MM-DD format. Append an entry to `data/words.json` with a stable unique ID, word, phonetic spelling, part of speech, category, definition, example and at least one named HTTPS link. Categories are `vocab` and `culture`. Set the part of speech to `CULTURE` for the latter. Run the tests after editing. Installed copies can retrieve additions after they reach the configured main-branch feed.

Give each entry two readings for the same US pronunciation. Check the intended sense and part of speech against [CMUdict](https://github.com/cmusphinx/cmudict) or the [Cambridge US pronunciation guide](https://dictionary.cambridge.org/pronunciation/english/). Some words have several accepted pronunciations.

- `phonetic` uses broad IPA between slashes, as in `/ləˈkɑ.nɪk/`. Separate syllables with a dot or a stress mark. Use `ˈ` before the primary stress and `ˌ` before secondary stress.
- `respelling` uses plain letters, hyphens between syllables and spaces between words, as in `luh-KAH-nik`. Capitalize the stressed syllable. Use `uh` for the weak vowel in *about*, `ih` as in *sit*, `ee` as in *see* and `ah` as in *father*.

The bundle takes precedence over cached additions. Ship a new app build to correct a bundled word and keep its ID unchanged so existing progress and lists still resolve. To replace a word, edit the entry in place and keep its ID, even if the ID no longer matches the word. Removing an entry shifts every later day, and devices with a cached feed reject a feed that is missing an ID.

When changing target configuration, keep `project.yml` and the checked-in Xcode project in sync. XcodeGen can regenerate the project with `xcodegen generate`.

## Game Center

Enable the Game Center capability on App ID `app.sublex.Sublex`. Do not add `gamekit` to `UIRequiredDeviceCapabilities`. In App Store Connect, turn Game Center on for the app and create these achievements with the exact IDs:

| ID | Title | Goal |
| --- | --- | --- |
| `sublex.streak.7` | First Week | 7-day streak |
| `sublex.streak.30` | Monthly Habit | 30-day streak |
| `sublex.streak.100` | Centurion | 100-day streak |
| `sublex.words.10` | Getting Started | 10 words learned |
| `sublex.words.50` | Lexicon | 50 words learned |
| `sublex.words.100` | Scholar | 100 words learned |
| `sublex.words.365` | Full Year | 365 words learned |
| `sublex.review.perfect` | Sharp Recall | One 5/5 flashcard session with no retries |

Use a Game Center sandbox account on device. Unsigned Simulator builds stay signed out and skip reporting.
