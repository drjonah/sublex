import Foundation

struct CloudSyncResult: Equatable {
    var state: CloudUserState
    var status: CloudSyncStatus
    var didChangeLocal: Bool
}

enum CloudSyncError: Error {
    case conflict
    case unavailable
    case invalidSnapshot
}

@MainActor
protocol CloudDatabaseClient: AnyObject {
    func accountAvailability() async -> CloudAccountAvailability
    func fetchState() async throws -> CloudUserState?
    func saveState(_ state: CloudUserState) async throws
}

@MainActor
final class CloudSyncEngine {
    private let client: CloudDatabaseClient
    private let defaultMerger: CloudStateMerger

    init(client: CloudDatabaseClient? = nil, calendar: Calendar = .current, dropTime: TimeInterval = 7 * 3600) {
        self.client = client ?? CloudKitClient()
        defaultMerger = CloudStateMerger(calendar: calendar, dropTime: dropTime)
    }

    func sync(local: CloudUserState, now: Date = Date(), merger: CloudStateMerger? = nil) async -> CloudSyncResult {
        let unchanged = CloudSyncResult(state: local, status: .unavailable, didChangeLocal: false)
        guard await client.accountAvailability() == .available else { return unchanged }
        for _ in 0..<3 {
            do {
                try Task.checkCancellation()
                let remote = try await client.fetchState() ?? CloudUserState()
                let merged = (merger ?? defaultMerger).merge(local, remote, now: now)
                try Task.checkCancellation()
                if merged != remote.normalized() {
                    try await client.saveState(merged)
                }
                return CloudSyncResult(state: merged, status: .on, didChangeLocal: merged != local.normalized())
            } catch CloudSyncError.conflict {
                // Another device saved after our read. Fetch its changes before retrying.
                continue
            } catch {
                return unchanged
            }
        }
        return unchanged
    }
}
