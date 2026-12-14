import Foundation
import GarminAPI
import Metrics
import Storage
import LoopCore

extension SyncEngine {
    func syncDaily(
        starts: DailyStarts,
        to: Day,
        state: SyncState,
        tracksResume: Bool,
        progress: (Double) -> Void
    ) async throws -> Set<Day> {
        typealias C = SyncConstants
        let summaryWindows = windows(from: starts.summary, to: to, maxDays: C.dailySummaryWindowDays)
        let hrvWindows = windows(from: starts.hrv, to: to, maxDays: C.hrvWindowDays)
        let sleepWindows = windows(from: starts.sleep, to: to, maxDays: C.sleepWindowDays)
        let batteryWindows = windows(from: starts.bodyBattery, to: to, maxDays: C.bodyBatteryWindowDays)
        let total = Double(summaryWindows.count + hrvWindows.count + sleepWindows.count + batteryWindows.count)
        var completed = 0.0
        var touched: Set<Day> = []
        let partialDaysStart = to.adding(days: -C.incrementalOverlapDays)

        func finish(_ window: ClosedRange<Day>, cursor: ReferenceWritableKeyPath<SyncState, String?>) throws {
            if tracksResume {
                state[keyPath: cursor] = min(window.upperBound.adding(days: 1), partialDaysStart).iso
            }
            try modelContext.save()
            completed += 1
            progress(completed / total)
        }

        for window in summaryWindows {
            try Task.checkCancellation()
            for dto in try await source.dailySummaries(from: window.lowerBound, to: window.upperBound) {
                try upsertDaily(dto.day) { $0.apply(dto) }
                touched.insert(dto.day)
            }
            try finish(window, cursor: \.resumeDailyFrom)
        }
        for window in hrvWindows {
            try Task.checkCancellation()
            for dto in try await source.hrvSummaries(from: window.lowerBound, to: window.upperBound) {
                try upsertDaily(dto.day) { $0.apply(dto) }
                touched.insert(dto.day)
            }
            try finish(window, cursor: \.resumeHRVFrom)
        }
        for window in sleepWindows {
            try Task.checkCancellation()
            for dto in try await source.sleepSummaries(from: window.lowerBound, to: window.upperBound) {
                try upsertDaily(dto.day) { $0.apply(dto) }
                touched.insert(dto.day)
            }
            try finish(window, cursor: \.resumeSleepFrom)
        }
        for window in batteryWindows {
            try Task.checkCancellation()
            let days = try await source.bodyBattery(from: window.lowerBound, to: window.upperBound)
            let samplesByDay = Dictionary(days.map { ($0.day, $0.samples) }, uniquingKeysWith: +)
            for dto in days {
                try upsertDaily(dto.day) { record in
                    let morningMax = record.sleepEndGMT.flatMap {
                        morningBodyBattery(day: dto.day, sleepEndMs: $0, samplesByDay: samplesByDay)
                    }
                    if let morningMax { record.bodyBatteryMorningMax = morningMax }
                }
                touched.insert(dto.day)
            }
            try finish(window, cursor: \.resumeBodyBatteryFrom)
        }
        return touched
    }

    private func morningBodyBattery(day: Day, sleepEndMs: Int64, samplesByDay: [Day: [BodyBatterySampleDTO]]) -> Int? {
        let samples = (-1...1).flatMap { samplesByDay[day.adding(days: $0)] ?? [] }
        let values = samples.compactMap { sample in
            sample.value.map { (Date(timeIntervalSince1970: Double(sample.timestampMs) / 1000), $0) }
        }
        return bodyBatteryMorningMax(values: values, sleepEnd: Date(timeIntervalSince1970: Double(sleepEndMs) / 1000))
    }
}
