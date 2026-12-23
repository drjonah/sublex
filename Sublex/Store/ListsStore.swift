import Foundation

typealias ListsStore = JSONStore<ListsState>

extension JSONStore where Value == ListsState {
    static var `default`: Self { .applicationFile("lists.json") }
}
