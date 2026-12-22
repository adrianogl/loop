import FITReader
import Foundation
import Storage
import SwiftData
import Sync
import LoopCore

enum ActivityWeatherStore {
    private typealias C = ActivityWeatherConstants

    @discardableResult
    static func refresh(container: ModelContainer, ids: Set<Int64>? = nil, now: Date = .now) async -> Set<Int64> {
        let context = ModelContext(container)
        let session = URLSession(configuration: .ephemeral)
        let pending = candidates(in: context, now: now).filter { ids?.contains($0.record.activityId) != false }
        guard !pending.isEmpty else { return [] }
        var requests: [WeatherRequest] = []
        for item in pending where !requests.contains(item.request) && requests.count < C.requestsPerRefresh {
            requests.append(item.request)
        }
        let cache = await fetchAll(requests, session: session)
        var updated: Set<Int64> = []
        for item in pending {
            guard case .answered(let hours) = cache[item.request] else { continue }
            item.record.weatherCheckedAt = now
            guard let hours, let weather = ActivityWeather.average(hours, start: item.start, end: item.end) else { continue }
            item.record.weatherTemperature = weather.temperature
            item.record.weatherDewPoint = weather.dewPoint
            item.record.weatherWindSpeed = weather.windSpeed
            item.record.weatherWindFrom = weather.windFrom
            item.record.weatherRadiation = weather.radiation
            item.record.weatherVersion = C.version
            updated.insert(item.record.activityId)
        }
        try? context.save()
        if !updated.isEmpty {
            _ = try? refreshThresholdZoneSeconds(in: context, limit: SyncConstants.backgroundThresholdRefreshLimit, changed: updated)
        }
        return updated
    }

    private static func fetchAll(_ requests: [WeatherRequest], session: URLSession) async -> [WeatherRequest: WeatherFetch] {
        await withTaskGroup(of: (WeatherRequest, WeatherFetch).self) { group in
            var results: [WeatherRequest: WeatherFetch] = [:]
            var next = requests.makeIterator()
            for _ in 0..<C.parallelRequests {
                guard let request = next.next() else { break }
                group.addTask { (request, await ActivityWeather.fetch(request, session: session)) }
            }
            while let (request, fetched) = await group.next() {
                results[request] = fetched
                if let request = next.next() {
                    group.addTask { (request, await ActivityWeather.fetch(request, session: session)) }
                }
            }
            return results
        }
    }

    private static func candidates(in context: ModelContext, now: Date) -> [(record: ActivityRecord, request: WeatherRequest, start: Date, end: Date)] {
        let since = now.addingTimeInterval(-C.backfillDays * C.secondsPerDay)
        let version = C.version
        let descriptor = FetchDescriptor<ActivityRecord>(
            predicate: #Predicate { $0.start >= since && $0.weatherVersion < version },
            sortBy: [SortDescriptor(\.start, order: .reverse)]
        )
        let records = (try? context.fetch(descriptor)) ?? []
        return records.compactMap { record in
            guard ActivityTypeKey.isRun(record.typeKey),
                  record.weatherTemperature != nil || (record.weatherCheckedAt.map({ now.timeIntervalSince($0) >= C.retryInterval }) ?? true),
                  let coordinate = startCoordinate(record) else { return nil }
            let end = end(record)
            guard end <= now else { return nil }
            return (record, ActivityWeather.request(coordinate: coordinate, start: record.start, end: end, now: now), record.start, end)
        }
    }

    static func end(_ record: ActivityRecord) -> Date {
        record.start.addingTimeInterval(record.duration ?? record.movingDuration ?? 0)
    }

    static func waitIsOver(_ record: ActivityRecord, now: Date = .now) -> Bool {
        now >= end(record).addingTimeInterval(C.scoreWaitAfterEnd)
    }

    static func hasAwaiting(container: ModelContainer, now: Date = .now) async -> Bool {
        await Task.detached(priority: .utility) {
            let since = now.addingTimeInterval(-C.backfillDays * C.secondsPerDay)
            let descriptor = FetchDescriptor<ActivityRecord>(
                predicate: #Predicate { $0.start >= since && $0.weatherTemperature == nil && $0.weatherCheckedAt == nil }
            )
            let records = (try? ModelContext(container).fetch(descriptor)) ?? []
            return records.contains { ActivityTypeKey.isRun($0.typeKey) && end($0) <= now && awaitsWeather($0, now: now) }
        }.value
    }

    static func awaitsWeather(_ record: ActivityRecord, now: Date = .now) -> Bool {
        guard record.weatherTemperature == nil, record.weatherCheckedAt == nil,
              record.start >= now.addingTimeInterval(-C.backfillDays * C.secondsPerDay) else { return false }
        return startCoordinate(record) != nil
    }

    private static func startCoordinate(_ record: ActivityRecord) -> Coordinate? {
        guard let data = record.routeData else { return nil }
        return (try? JSONDecoder().decode([Coordinate].self, from: data))?.first
    }
}
