import Foundation

/// One ordered writer for the three small JSON stores. Reading waits for prior
/// writes, including when a second model opens the same file.
private let storageQueue = DispatchQueue(label: "app.sublex.storage", qos: .userInitiated)

struct JSONStore<Value: Codable> {
    let fileURL: URL

    func read() throws -> Value? {
        try storageQueue.sync {
            do {
                return try JSONDecoder().decode(Value.self, from: Data(contentsOf: fileURL))
            } catch CocoaError.fileReadNoSuchFile {
                return nil
            }
        }
    }

    func save(_ value: Value, onFailure: (@MainActor () -> Void)? = nil) {
        storageQueue.async {
            do {
                try JSONEncoder().encode(value).write(to: fileURL, options: .atomic)
            } catch {
                DispatchQueue.main.async { onFailure?() }
            }
        }
    }

    static func applicationFile(_ name: String) -> Self {
        let directory = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return Self(fileURL: directory.appendingPathComponent(name))
    }

    /// A throwaway file for previews, screenshots and tests.
    static func temporary() -> Self {
        Self(fileURL: .temporaryDirectory.appendingPathComponent(UUID().uuidString))
    }
}

typealias ProgressStore = JSONStore<QueueState>
typealias ListsStore = JSONStore<ListsState>
typealias ReviewStore = JSONStore<ReviewState>
