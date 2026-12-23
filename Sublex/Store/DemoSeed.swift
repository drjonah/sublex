import Foundation

/// Launch-argument fixtures for Simulator screenshots. Not used in normal runs.
enum DemoSeed {
    static let todayArg = "-screenshotToday"
    static let archiveArg = "-screenshotArchive"
    static let archiveSearchArg = "-screenshotArchiveSearch"
    static let reviewArg = "-screenshotReview"
    static let settingsArg = "-screenshotSettings"

    static var arguments: [String] {
        #if DEBUG
        ProcessInfo.processInfo.arguments
        #else
        []
        #endif
    }
    static var wantsToday: Bool { arguments.contains(todayArg) }
    static var wantsArchive: Bool { arguments.contains(archiveArg) }
    static var wantsArchiveSearch: Bool { arguments.contains(archiveSearchArg) }
    static var wantsReview: Bool { arguments.contains(reviewArg) }
    static var wantsSettings: Bool { arguments.contains(settingsArg) }
    static var isActive: Bool {
        wantsToday || wantsArchive || wantsArchiveSearch || wantsReview || wantsSettings
    }

    static let learnedIDs = [
        "laconic", "kayfabe", "eschew", "mellifluous",
        "sanguine", "ephemeral", "ubiquitous", "petrichor",
        "sonder", "quixotic", "halcyon", "doomscrolling",
        "austere", "pellucid"
    ]

    struct Fixture {
        var state: QueueState
        var lists: [WordList]
        var reviews: [String: ReviewRecord]
    }

    static func twoWeekFixture(words: [Word], now: Date = Date(), calendar: Calendar = .current) -> Fixture {
        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int, hour: Int = 9) -> Date {
            calendar.date(byAdding: .day, value: offset, to: today).flatMap {
                calendar.date(bySettingHour: hour, minute: 0, second: 0, of: $0)
            } ?? today
        }

        let present = Set(words.map(\.id))
        var learned: [String: Date] = [:]
        for (index, id) in learnedIDs.enumerated() where present.contains(id) {
            learned[id] = day(-index)
        }

        let remaining = words.map(\.id).filter { learned[$0] == nil }
        var state = QueueState()
        state.learned = learned
        state.unseen = Array(remaining.dropFirst())
        state.currentID = remaining.first
        state.currentDropDay = QueueEngine().dropDay(for: now)
        if let missed = remaining.dropFirst().first {
            state.missed = [missed: day(-4)]
        }
        state.streak = 4
        state.bestStreak = 9
        state.lastLearnedDropDay = QueueEngine().dropDay(for: day(-1))

        let jonahIDs = ["laconic", "eschew", "mellifluous", "ephemeral", "sonder", "halcyon", "austere"]
            .filter { learned[$0] != nil }
        let meganIDs = ["kayfabe", "sanguine", "ubiquitous", "petrichor", "quixotic", "doomscrolling", "pellucid"]
            .filter { learned[$0] != nil }
        let lists = [
            WordList(name: "Jonah's Favorites", wordIDs: jonahIDs, createdAt: day(-12)),
            WordList(name: "Megan's Favorites", wordIDs: meganIDs, createdAt: day(-10)),
            WordList(name: "Shortlist", wordIDs: ["laconic", "kayfabe"].filter { learned[$0] != nil }, createdAt: day(-3))
        ]
        return Fixture(state: state, lists: lists, reviews: [:])
    }
}
