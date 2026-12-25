import XCTest
@testable import Sublex

final class AchievementCatalogTests: XCTestCase {
    func testAchievementIDsMatchAppStoreConnectExactly() {
        XCTAssertEqual(
            SublexAchievement.allCases.map(\.rawValue),
            [
                "sublex.streak.7",
                "sublex.streak.30",
                "sublex.streak.100",
                "sublex.words.10",
                "sublex.words.50",
                "sublex.words.100",
                "sublex.words.365",
                "sublex.review.perfect"
            ]
        )
        XCTAssertEqual(SublexAchievement.streak7.title, "First Week")
        XCTAssertEqual(SublexAchievement.streak30.title, "Monthly Habit")
        XCTAssertEqual(SublexAchievement.streak100.title, "Centurion")
        XCTAssertEqual(SublexAchievement.words10.title, "Getting Started")
        XCTAssertEqual(SublexAchievement.words50.title, "Lexicon")
        XCTAssertEqual(SublexAchievement.words100.title, "Scholar")
        XCTAssertEqual(SublexAchievement.words365.title, "Full Year")
        XCTAssertEqual(SublexAchievement.reviewPerfect.title, "Sharp Recall")
    }
}

final class AchievementEvaluatorTests: XCTestCase {
    func testStreakBoundariesUseBestOrCurrentAndStayMonotonic() {
        XCTAssertEqual(percent(.streak7, current: 0, best: 0), 0)
        XCTAssertEqual(percent(.streak7, current: 6, best: 0), 6.0 / 7.0 * 100, accuracy: 0.0001)
        XCTAssertEqual(percent(.streak7, current: 7, best: 0), 100)
        XCTAssertEqual(percent(.streak7, current: 0, best: 7), 100)
        XCTAssertEqual(percent(.streak30, current: 7, best: 7), 7.0 / 30.0 * 100, accuracy: 0.0001)
        XCTAssertEqual(percent(.streak30, current: 30, best: 12), 100)
        XCTAssertEqual(percent(.streak100, current: 30, best: 30), 30)
        XCTAssertEqual(percent(.streak100, current: 4, best: 100), 100)
        XCTAssertEqual(percent(.streak100, current: 100, best: 40), 100)
    }

    func testLearnedWordBoundaries() {
        XCTAssertEqual(percent(.words10, learned: 0), 0)
        XCTAssertEqual(percent(.words10, learned: 9), 90)
        XCTAssertEqual(percent(.words10, learned: 10), 100)
        XCTAssertEqual(percent(.words50, learned: 10), 20)
        XCTAssertEqual(percent(.words50, learned: 50), 100)
        XCTAssertEqual(percent(.words100, learned: 50), 50)
        XCTAssertEqual(percent(.words100, learned: 100), 100)
        XCTAssertEqual(percent(.words365, learned: 100), 100.0 / 365.0 * 100, accuracy: 0.0001)
        XCTAssertEqual(percent(.words365, learned: 365), 100)
        XCTAssertEqual(percent(.words365, learned: 400), 100)
    }

    func testPerfectReviewIsBinary() {
        XCTAssertEqual(percent(.reviewPerfect, perfect: 0), 0)
        XCTAssertEqual(percent(.reviewPerfect, perfect: 1), 100)
        XCTAssertEqual(percent(.reviewPerfect, perfect: 4), 100)
    }

    func testPercentagesClampToZeroThroughOneHundred() {
        XCTAssertEqual(percent(.streak7, current: -3, best: -8), 0)
        XCTAssertEqual(percent(.words10, learned: -1), 0)
        XCTAssertEqual(percent(.reviewPerfect, perfect: -2), 0)
        XCTAssertEqual(percent(.streak100, current: 250, best: 250), 100)
        XCTAssertEqual(AchievementEvaluator.clampedPercent(-10, target: 7), 0)
        XCTAssertEqual(AchievementEvaluator.clampedPercent(20, target: 7), 100)
        XCTAssertEqual(AchievementEvaluator.clampedPercent(3, target: 0), 0)
    }

    func testAllProgressReportsEveryCatalogID() {
        let progress = AchievementEvaluator.allProgress(
            currentStreak: 7, bestStreak: 7, learnedCount: 10, perfectReviewSessions: 0
        )
        XCTAssertEqual(progress.map(\.id), SublexAchievement.allCases.map(\.rawValue))
        XCTAssertEqual(progress.first { $0.achievement == .streak7 }?.percentComplete, 100)
        XCTAssertEqual(progress.first { $0.achievement == .words10 }?.percentComplete, 100)
        XCTAssertEqual(progress.first { $0.achievement == .reviewPerfect }?.percentComplete, 0)
    }

    func testAdvancedSkipsStoredProgressAndFinishedAchievements() {
        let progress = AchievementEvaluator.allProgress(
            currentStreak: 7, bestStreak: 7, learnedCount: 10, perfectReviewSessions: 0
        )
        let first = AchievementEvaluator.advanced(progress, beyond: [:])
        XCTAssertFalse(first.contains { $0.achievement == .reviewPerfect })
        XCTAssertTrue(first.contains { $0.achievement == .streak7 })

        let stored = Dictionary(uniqueKeysWithValues: progress.map { ($0.id, $0.percentComplete) })
        XCTAssertTrue(AchievementEvaluator.advanced(progress, beyond: stored).isEmpty)

        let next = AchievementEvaluator.allProgress(
            currentStreak: 8, bestStreak: 8, learnedCount: 11, perfectReviewSessions: 0
        )
        XCTAssertEqual(
            AchievementEvaluator.advanced(next, beyond: stored).map(\.achievement),
            [.streak30, .streak100, .words50, .words100, .words365]
        )
    }

    private func percent(
        _ achievement: SublexAchievement,
        current: Int = 0,
        best: Int = 0,
        learned: Int = 0,
        perfect: Int = 0
    ) -> Double {
        AchievementEvaluator.percentComplete(
            for: achievement,
            currentStreak: current,
            bestStreak: best,
            learnedCount: learned,
            perfectReviewSessions: perfect
        )
    }
}

final class GameCenterProgressStoreTests: XCTestCase {
    func testLegacyProgressDecodesWithoutPerfectReviewCount() throws {
        let json = """
        {"unseen":[],"learned":{},"skipped":[],"streak":0}
        """
        let state = try JSONDecoder().decode(QueueState.self, from: Data(json.utf8))
        XCTAssertNil(state.perfectReviewCount)
    }

    func testMissingGameCenterPreferenceDefaultsOn() throws {
        XCTAssertNil(AppSettings.default.gameCenterEnabled)
        let data = try JSONEncoder().encode(AppSettings.default)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertNil(decoded.gameCenterEnabled)
    }
}

@MainActor
final class AppModelGameCenterTests: XCTestCase {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func date(_ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    func words(_ count: Int) -> [Word] {
        (0..<count).map {
            Word(id: "w\($0)", word: "w\($0)", phonetic: "", partOfSpeech: "adj.", category: .vocab,
                 definition: "d", example: "e", links: [])
        }
    }

    func testLearnReportsExactAchievementIDs() {
        var now = date(20)
        let gameCenter = MockGameCenterReporting()
        let model = makeModel(now: { now }, gameCenter: gameCenter, wordCount: 12)
        model.authenticateGameCenter()
        XCTAssertEqual(gameCenter.reports.count, 1)
        XCTAssertEqual(Set(gameCenter.lastIDs), Set(SublexAchievement.allCases.map(\.rawValue)))

        model.learn()
        XCTAssertEqual(gameCenter.lastPercent(for: "sublex.words.10"), 10)
        XCTAssertEqual(gameCenter.lastPercent(for: "sublex.streak.7"), 1.0 / 7.0 * 100, accuracy: 0.0001)
        XCTAssertEqual(gameCenter.lastPercent(for: "sublex.review.perfect"), 0)

        for day in 21...29 {
            now = date(day)
            model.refresh()
            model.learn()
        }
        XCTAssertEqual(model.state.learned.count, 10)
        XCTAssertEqual(gameCenter.lastPercent(for: "sublex.words.10"), 100)
        XCTAssertTrue(gameCenter.lastIDs.contains("sublex.words.10"))
        XCTAssertTrue(gameCenter.lastIDs.contains("sublex.streak.7"))
    }

    func testPerfectFiveCardReviewReportsSharpRecall() {
        var now = date(20)
        let gameCenter = MockGameCenterReporting()
        let model = makeModel(now: { now }, gameCenter: gameCenter, wordCount: 8)
        for day in 20...24 {
            now = date(day)
            model.refresh()
            model.learn()
        }
        XCTAssertEqual(model.state.learned.count, 5)

        var session = model.makeReviewSession()
        var records = model.reviewRecords
        XCTAssertEqual(session.plannedCount, 5)
        while session.currentID != nil {
            session.reveal()
            session.gotIt(records: &records, now: now)
        }
        model.saveReviewRecords(records)
        model.completeReviewSession(session)

        XCTAssertEqual(model.state.perfectReviewCount, 1)
        XCTAssertEqual(gameCenter.lastPercent(for: "sublex.review.perfect"), 100)
        XCTAssertTrue(gameCenter.lastIDs.contains("sublex.review.perfect"))
    }

    func testImperfectReviewDoesNotTriggerSharpRecall() {
        var now = date(20)
        let gameCenter = MockGameCenterReporting()
        let model = makeModel(now: { now }, gameCenter: gameCenter, wordCount: 8)
        for day in 20...24 {
            now = date(day)
            model.refresh()
            model.learn()
        }

        var session = model.makeReviewSession()
        var records = model.reviewRecords
        session.reveal()
        session.forgot(records: &records)
        while session.currentID != nil {
            session.reveal()
            session.gotIt(records: &records, now: now)
        }
        model.saveReviewRecords(records)
        let reportsBefore = gameCenter.reports.count
        model.completeReviewSession(session)

        XCTAssertNil(model.state.perfectReviewCount)
        XCTAssertEqual(gameCenter.reports.count, reportsBefore)
        XCTAssertNotEqual(gameCenter.lastPercent(for: "sublex.review.perfect"), 100)
    }

    func testShortReviewDoesNotTriggerSharpRecall() {
        var now = date(20)
        let gameCenter = MockGameCenterReporting()
        let model = makeModel(now: { now }, gameCenter: gameCenter, wordCount: 4)
        for day in 20...22 {
            now = date(day)
            model.refresh()
            model.learn()
        }
        XCTAssertEqual(model.state.learned.count, 3)

        var session = model.makeReviewSession()
        var records = model.reviewRecords
        XCTAssertEqual(session.plannedCount, 3)
        while session.currentID != nil {
            session.reveal()
            session.gotIt(records: &records, now: now)
        }
        model.saveReviewRecords(records)
        model.completeReviewSession(session)

        XCTAssertNil(model.state.perfectReviewCount)
        XCTAssertEqual(gameCenter.lastPercent(for: "sublex.review.perfect"), 0)
    }

    func testDisabledGameCenterDoesNotReport() {
        let now = date(20)
        let gameCenter = MockGameCenterReporting()
        let model = makeModel(now: { now }, gameCenter: gameCenter, wordCount: 4)
        model.setGameCenterEnabled(false)
        model.authenticateGameCenter()
        model.learn()
        XCTAssertTrue(gameCenter.reports.isEmpty)
        XCTAssertEqual(gameCenter.authenticateCalls, 0)
    }

    func testAppModelWithoutReporterNeverTouchesGameKit() {
        let now = date(20)
        let model = makeModel(now: { now }, gameCenter: nil, wordCount: 2)
        model.authenticateGameCenter()
        model.learn()
        XCTAssertTrue(model.isLearned)
        XCTAssertFalse(model.isGameCenterAuthenticated)
    }

    private func makeModel(
        now: @escaping () -> Date,
        gameCenter: GameCenterReporting?,
        wordCount: Int
    ) -> AppModel {
        AppModel(
            words: words(wordCount),
            store: ProgressStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)),
            engine: QueueEngine(calendar: calendar, dropTime: 7 * 3600),
            gameCenter: gameCenter,
            clock: now
        )
    }
}

@MainActor
private final class MockGameCenterReporting: GameCenterReporting {
    var isAuthenticated = true
    private(set) var authenticateCalls = 0
    private(set) var reports: [[AchievementProgress]] = []

    func authenticate(completion: @escaping @MainActor () -> Void) {
        authenticateCalls += 1
        if isAuthenticated { completion() }
    }

    func report(_ progress: [AchievementProgress]) {
        reports.append(progress)
    }

    var lastIDs: [String] { reports.last?.map(\.id) ?? [] }

    func lastPercent(for id: String) -> Double {
        reports.last?.first { $0.id == id }?.percentComplete ?? -1
    }
}
