import CloudKit
import Foundation

/// A single versioned record keeps list deletions and progress atomic. Using an
/// asset lets the history grow without consuming the record's inline field budget.
@MainActor
final class CloudKitClient: CloudDatabaseClient {
    private let accountKey = "cloudSync.owner"
    private var container: CKContainer?
    private var fetchedRecord: CKRecord?

    func accountAvailability() async -> CloudAccountAvailability {
        // The unsigned simulator and isolated test host must never initialize CloudKit.
        #if targetEnvironment(simulator)
        return .unavailable
        #else
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return .unavailable }
        let container = CKContainer(identifier: "iCloud.app.sublex.Sublex")
        do {
            guard try await container.accountStatus() == .available else { return .unavailable }
            let owner = try await container.userRecordID().recordName
            if let bound = UserDefaults.standard.string(forKey: accountKey), bound != owner {
                return .unavailable
            }
            UserDefaults.standard.set(owner, forKey: accountKey)
            self.container = container
            return .available
        } catch {
            return .unavailable
        }
        #endif
    }

    private func database() async throws -> CKDatabase {
        guard let container, let owner = UserDefaults.standard.string(forKey: accountKey),
              try await container.userRecordID().recordName == owner else { throw CloudSyncError.unavailable }
        return container.privateCloudDatabase
    }

    func fetchState() async throws -> CloudUserState? {
        fetchedRecord = nil
        let database = try await database()
        let id = CKRecord.ID(recordName: "snapshot-v1")
        let record: CKRecord
        do {
            record = try await database.record(for: id)
        } catch let error as CKError where error.code == .unknownItem {
            fetchedRecord = CKRecord(recordType: "SublexSnapshot", recordID: id)
            return nil
        }
        guard record.recordType == "SublexSnapshot", (record["version"] as? NSNumber)?.intValue == 1,
              let asset = record["payload"] as? CKAsset, let url = asset.fileURL else {
            throw CloudSyncError.invalidSnapshot
        }
        let state = try JSONDecoder().decode(CloudUserState.self, from: Data(contentsOf: url))
        guard Set(state.lists.map(\.id)).count == state.lists.count,
              state.learnedDays?.allSatisfy(QueueEngine.isCalendarDate) != false else {
            throw CloudSyncError.invalidSnapshot
        }
        fetchedRecord = record
        return state
    }

    func saveState(_ state: CloudUserState) async throws {
        guard let record = fetchedRecord else { throw CloudSyncError.unavailable }
        let database = try await database()
        let file = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try JSONEncoder().encode(state).write(to: file, options: .atomic)
        record["version"] = NSNumber(value: 1)
        record["payload"] = CKAsset(fileURL: file)
        do {
            // Saving the fetched instance preserves its server change tag.
            _ = try await database.save(record)
        } catch let error as CKError where error.code == .serverRecordChanged {
            throw CloudSyncError.conflict
        }
    }
}
