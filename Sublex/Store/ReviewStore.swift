import Foundation

typealias ReviewStore = JSONStore<ReviewState>

extension JSONStore where Value == ReviewState {
    static var `default`: Self { .applicationFile("review.json") }
    func load() -> ReviewState { (try? read()) ?? ReviewState() }
}
