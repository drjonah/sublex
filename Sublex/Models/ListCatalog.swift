import Foundation

enum ListSort: String, CaseIterable, Identifiable {
    case recent
    case name
    case wordCount

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recent: return "Recent"
        case .name: return "Name"
        case .wordCount: return "Word count"
        }
    }
}

enum ListCatalog {
    static func filtered(_ lists: [WordList], query: String, sort: ListSort) -> [WordList] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matched = needle.isEmpty ? lists : lists.filter { $0.name.lowercased().contains(needle) }
        return matched.sorted { lhs, rhs in
            switch sort {
            case .recent:
                if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            case .name:
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            case .wordCount:
                if lhs.wordCount != rhs.wordCount { return lhs.wordCount > rhs.wordCount }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }
    }
}
