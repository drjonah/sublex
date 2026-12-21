import Foundation

/// Launch-argument fixtures for Simulator screenshots. Not used in normal runs.
enum DemoSeed {
    static let archiveArg = "-screenshotArchive"
    static let settingsArg = "-screenshotSettings"

    static var arguments: [String] { ProcessInfo.processInfo.arguments }
    static var wantsArchive: Bool { arguments.contains(archiveArg) }
    static var wantsSettings: Bool { arguments.contains(settingsArg) }
    static var isActive: Bool { wantsArchive || wantsSettings }

    static func prepareIfNeeded(words: [Word], progress: ProgressStore, lists: ListsStore, settings: SettingsStore) {
        guard isActive else { return }
        var prefs = AppSettings.default
        prefs.appearance = .light
        settings.save(prefs)

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func day(_ offset: Int, hour: Int = 9) -> Date {
            calendar.date(byAdding: .day, value: offset, to: today).flatMap {
                calendar.date(bySettingHour: hour, minute: 0, second: 0, of: $0)
            } ?? today
        }

        let learnedIDs = [
            "laconic", "kayfabe", "eschew", "mellifluous",
            "sanguine", "ephemeral", "ubiquitous", "petrichor",
            "sonder", "quixotic", "halcyon", "doomscrolling",
            "austere", "pellucid", "taciturn", "serendipity"
        ]
        var learned: [String: Date] = [:]
        for (index, id) in learnedIDs.enumerated() where words.contains(where: { $0.id == id }) {
            learned[id] = day(-index)
        }

        let remaining = words.map(\.id).filter { learned[$0] == nil }
        var state = QueueState()
        state.learned = learned
        state.unseen = Array(remaining.dropFirst())
        state.currentID = remaining.first
        state.currentDropDay = QueueEngine().dropDay(for: Date())
        state.streak = 4
        state.lastLearnedDropDay = QueueEngine().dropDay(for: day(-1))
        progress.save(state)

        // Keep the visible history bookmark on laconic only, matching the mockup.
        let visibleHistory = ["laconic", "kayfabe", "eschew", "mellifluous", "sanguine"]
        let jonahIDs = (["laconic"] + learnedIDs.filter { !visibleHistory.contains($0) }.prefix(11))
            .filter { learned[$0] != nil }
        let meganIDs = Array(learnedIDs.suffix(8)).filter { learned[$0] != nil }
        lists.save(ListsState(lists: [
            WordList(name: "Jonah's Favorites", wordIDs: jonahIDs, createdAt: day(-12)),
            WordList(name: "Megan's Favorites", wordIDs: meganIDs, createdAt: day(-10))
        ]))
    }
}
