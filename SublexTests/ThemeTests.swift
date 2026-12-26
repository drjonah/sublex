import SwiftUI
import XCTest
@testable import Sublex

@MainActor
final class ThemeTests: XCTestCase {
    private let word = Word(id: "laconic", word: "laconic", phonetic: "/l/", partOfSpeech: "adj.",
                            category: .vocab, definition: "Brief.", example: "e", links: [])

    func testTextIsReadableInEveryTheme() {
        for theme in ColorTheme.allCases {
            for dark in [false, true] {
                let colors = theme.palette(dark: dark)
                let name = "\(theme.title), dark \(dark)"
                for surface in [colors.background, colors.grouped, colors.card, colors.raised] {
                    XCTAssertGreaterThanOrEqual(contrast(colors.foreground, surface), 4.5, name)
                    XCTAssertGreaterThanOrEqual(contrast(colors.secondary, surface), 4.5, name)
                }
                XCTAssertGreaterThanOrEqual(contrast(colors.accent, colors.background), 4.5, name)
                XCTAssertGreaterThanOrEqual(contrast(colors.accent, colors.card), 4.5, name)
                XCTAssertGreaterThanOrEqual(contrast(colors.onAccent, colors.accent), 4.5, name)
                XCTAssertGreaterThanOrEqual(contrast(.white, colors.track), 3, name)
            }
        }
    }

    func testMidnightIsAlwaysDark() {
        XCTAssertEqual(ColorTheme.midnight.colorScheme(for: .light), .dark)
        XCTAssertEqual(ColorTheme.midnight.colorScheme(for: .system), .dark)
        XCTAssertEqual(ColorTheme.paper.colorScheme(for: .light), .light)
        XCTAssertNil(ColorTheme.paper.colorScheme(for: .system))
    }

    func testSettingsFromBeforeThemesStayMono() throws {
        let data = try JSONEncoder().encode(AppSettings.default)
        XCTAssertFalse(String(bytes: data, encoding: .utf8)?.contains("colorTheme") ?? true)
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: data).theme, .mono)
    }

    func testThemeIsSavedAndReachesTheWidgetAndPinnedWord() throws {
        let suite = "theme.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settingsStore = SettingsStore(defaults: defaults)
        let widgetStore = WidgetSnapshotStore(defaults: defaults)
        let activities = FakeLiveActivities()
        let model = AppModel(words: [word], store: .temporary(), settingsStore: settingsStore, widgetStore: widgetStore,
                             liveActivities: activities)
        model.updateSettings { $0.theme = .midnight }
        model.updateSettings { $0.appearance = .dark }

        XCTAssertEqual(settingsStore.load().theme, .midnight)
        XCTAssertFalse(widgetStore.timeline().isEmpty)
        XCTAssertTrue(widgetStore.timeline().allSatisfy { $0.theme == .midnight && $0.appearance == .dark })
        let pinned = activities.lastSync?.content(activitiesEnabled: true)
        XCTAssertEqual(pinned?.theme, .midnight)
    }

    func testWidgetFollowsAppearanceExceptWithoutABackground() {
        var snapshot = WidgetSnapshot.placeholder
        XCTAssertFalse(snapshot.palette(systemIsDark: false, showsBackground: true).isDark)
        XCTAssertTrue(snapshot.palette(systemIsDark: true, showsBackground: true).isDark)
        snapshot.appearance = .light
        XCTAssertFalse(snapshot.palette(systemIsDark: true, showsBackground: true).isDark)
        XCTAssertTrue(snapshot.palette(systemIsDark: false, showsBackground: false).isDark)
    }

    private func contrast(_ first: Color, _ second: Color) -> Double {
        let lighter = max(luminance(first), luminance(second))
        let darker = min(luminance(first), luminance(second))
        return (lighter + 0.05) / (darker + 0.05)
    }

    private func luminance(_ color: Color) -> Double {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
        UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: nil)
        let linear = [red, green, blue].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }
}
