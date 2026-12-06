import Foundation
import TrainingCore

public enum GarminWeekStart {
    private typealias C = GarminWeekStartConstants

    public static func fetch(client: GarminAccountClient) async throws -> WeekStart {
        try weekStart(in: try await client.get(C.path))
    }

    public static func save(_ start: WeekStart, client: GarminAccountClient) async throws {
        let current = try await client.get(C.path)
        guard try weekStart(in: current) != start else { return }
        _ = try await client.put(C.path, body: try replacing(start, in: current))
        guard try await fetch(client: client) == start else { throw GarminWeekStartError.notApplied }
    }

    static func weekStart(in data: Data) throws -> WeekStart {
        guard let settings = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let day = settings[C.field] as? [String: Any],
              let name = (day[C.dayName] as? String)?.lowercased(),
              let start = WeekStart(rawValue: name)
        else { throw GarminWeekStartError.unreadable }
        return start
    }

    static func replacing(_ start: WeekStart, in data: Data) throws -> Data {
        guard var settings = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw GarminWeekStartError.unreadable }
        settings[C.field] = day(start)
        return try JSONSerialization.data(withJSONObject: settings, options: [.sortedKeys])
    }

    private static func day(_ start: WeekStart) -> [String: Any] {
        let id = start == .sunday ? C.sundayId : C.mondayId
        return [C.dayId: id, C.dayName: start.rawValue, C.sortOrder: id, C.isPossibleFirstDay: true]
    }
}
