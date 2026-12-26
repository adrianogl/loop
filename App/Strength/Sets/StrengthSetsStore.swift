import Foundation

struct StrengthSetsStore: Sendable {
    private let file: JSONFileStore<StrengthSetsRecord>

    init(url: URL = AccountScope.current.strengthSetsURL) {
        file = JSONFileStore(url: url)
    }

    func record(activityId: Int64) -> StrengthSetsRecord? {
        file.read().first { $0.activityId == activityId }
    }

    func save(_ record: StrengthSetsRecord) {
        _ = try? file.mutate { records in
            if let index = records.firstIndex(where: { $0.activityId == record.activityId }) {
                guard records[index] != record, !(records[index].origin == .live && record.origin == .garmin) else { return false }
                records[index] = record
            } else {
                records.append(record)
            }
            return true
        }
    }
}
