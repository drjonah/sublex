# Sublex M4 plan

Locked scope for Milestone 4 on `developer`. Design bar: monochrome editorial craft (Apple HIG, Things 3), flat content, Liquid Glass only on bottom chrome.

## Design tokens (`SublexTheme`)
- Light: white background, black text. Dark: black background, white text.
- New York serif: words and screen titles only.
- SF Pro: definitions, metadata, labels, controls.
- Margins 24pt. Cards and list tiles radius 14pt, flat, hairline `0.5pt`. Settings rows 48pt.
- No glass on cards, rows, or sheets.

## App icon
Master asset is the supplied 1024×1024 `S.` PNG: matte black field, white editorial serif. Light and Dark use that file. Tinted is the same glyph in white on a transparent field.

## Bottom chrome
Floating `Today | Archive` capsule. iOS 26: `GlassEffectContainer` + `.glassEffect(.regular.interactive(), in: Capsule())`. iOS 17–25: `.ultraThinMaterial` and a hairline stroke. Archive adds a circular search orb. Tapping it expands a thumb-level search bar and filter chips (`All`, `Noun`, `Verb`, `Adj`, `Culture`, `This week`, `This month`). Search matches word, definition, part of speech, and formatted dates, combined with the active chip. Tapping Archive while scrolled snaps back to the top.

## Pronunciation
`PronunciationService` wraps `AVSpeechSynthesizer`, prefers a US English voice, and stops any prior utterance. Speaker control sits on the phonetic line of Today, word detail, and review.

## Flashcard review
`ReviewSession` picks up to 5 learned words: unreviewed first, then previously missed, then least recently reviewed. Forgot re-queues the word and raises future priority. Got it marks the word reviewed and advances.

## Archive lists
Horizontal lists row stays. `See all (N) >` opens `AllListsView` with search, sort (Recent / Name / Word count), and `+ New`.

## Lock Screen widgets
`SublexWidgetExtension` adds `.accessoryRectangular` (word + concise definition) and `.accessoryInline` (word only), reading the existing App Group `WidgetSnapshot`.

## Settings
Grouped monochrome sections, aligned notification rows, version footer `Sublex <version> (<build>)`. Debug builds add Seed 2 weeks of demo history and Reset local data.

## Verification
Unit tests for review, search, pronunciation, Lock Screen snapshot text, and version formatting. `xcodegen generate`, unsigned Simulator builds, full `xcodebuild test` on iPhone 17. Screenshots in `docs/screenshots/`.
