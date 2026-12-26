import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
@testable import loop

@MainActor
enum DetailedSectionsFixtures {
    private typealias F = DetailedNarrativeFixtures
    private typealias S = SyntheticRun

    enum Workout: String, CaseIterable { case vo2, limiar, longao, rodagem }

    static let easy = F.continuous([335, 331, 329, 330, 328, 331, 329, 330, 332, 328], heartRates: [128, 133, 135, 136, 136, 137, 137, 138, 138, 139])

    static let twelve = F.repeats([226, 231, 232, 233, 234, 234, 235, 233, 231, 230, 231, 230], short: [222, 221, 220], heartRate: 154, heartRateStep: 0.7)

    static func thresholds(_ paces: [Double], meters: Double = 2_000, heartRate: Double) -> SyntheticRun {
        let reps = paces.enumerated().flatMap { index, pace in
            [
                S.Segment(step: 1, intensity: .active, meters: meters, seconds: pace * meters / 1_000, heartRateFrom: heartRate + Double(index) * 3, heartRateTo: heartRate + Double(index) * 3),
                S.Segment(step: 2, intensity: .rest, meters: 10, seconds: 120, heartRateFrom: heartRate, heartRateTo: 130),
            ]
        }
        return SyntheticRun(
            steps: [
                S.step(0, .warmup, meters: 2_000), S.step(1, .active, meters: meters, target: S.pace(244, 252)), S.rest(2, seconds: 120), S.repeats(3, from: 1, count: paces.count),
                S.step(4, .cooldown, meters: 1_000),
            ],
            segments: [S.Segment(step: 0, intensity: .warmup, meters: 2_000, seconds: 640, heartRateFrom: 130, heartRateTo: 138)] + reps
                + [S.Segment(step: 4, intensity: .cooldown, meters: 1_000, seconds: 330, heartRateFrom: 140, heartRateTo: 135)]
        )
    }

    static func records(_ workout: Workout) -> [ActivityRecord] {
        func previous(_ run: SyntheticRun, _ name: String, _ offset: Int64, _ daysAgo: Int) -> ActivityRecord { F.record(run, name: name, id: F.garminId + 900 + offset, daysAgo: daysAgo) }
        let kilometers = [Workout.vo2: 9, .limiar: 13, .longao: 14, .rodagem: 13][workout] ?? 10
        let week = ([(12, 2), (10, 4)] + [10, 12, 17, 19, 24, 26, 31, 33].map { (kilometers, $0) }).map { length, daysAgo in
            F.record(F.continuous(Array(repeating: 334, count: length), heartRates: Array(repeating: 140, count: length)), name: "Regenerativo", id: F.garminId + 950 + Int64(daysAgo), daysAgo: daysAgo)
        }
        switch workout {
        case .vo2:
            return [measured(F.record(twelve, name: "VO2 12x400"), effect: 3.6, zones: [600, 900, 480, 540, 360])] + [
                previous(F.repeats(heartRate: 166), "VO2 8x400", 1, 9), previous(thresholds([235, 236, 238, 237, 236], meters: 1_000, heartRate: 168), "VO2 5x1km", 2, 16),
            ] + week
        case .limiar:
            return [measured(F.record(thresholds([249, 247, 248, 248], heartRate: 160), name: "Limiar 4x2km"), effect: 3.4, zones: [500, 700, 500, 1_500, 420])] + [
                previous(thresholds([252, 253, 254], heartRate: 166), "Limiar 3x2km", 1, 7), previous(thresholds([250, 252, 253, 254], heartRate: 165), "Limiar 4x2km", 2, 14),
            ] + week
        case .longao:
            return [measured(F.record(F.long, name: "Longão 16 km", climbingKm: 15), effect: 3.9, zones: [300, 3_600, 700, 60, 0])] + [
                previous(F.continuous(Array(repeating: 296, count: 14), heartRates: Array(repeating: 148, count: 14)), "Longão 14 km", 1, 7),
                previous(F.continuous(Array(repeating: 298, count: 13), heartRates: Array(repeating: 149, count: 13)), "Longão 13 km", 2, 14),
                previous(F.continuous(Array(repeating: 300, count: 15), heartRates: Array(repeating: 151, count: 15)), "Longão 15 km", 3, 21),
            ] + week
        case .rodagem:
            return [measured(F.record(easy, name: "Rodagem 10 km"), effect: 2.4, zones: [900, 2_400, 0, 0, 0])] + [
                previous(F.continuous(Array(repeating: 332, count: 8), heartRates: Array(repeating: 138, count: 8)), "Rodagem 8 km", 1, 5),
                previous(F.continuous(Array(repeating: 330, count: 10), heartRates: Array(repeating: 139, count: 10)), "Rodagem 10 km", 2, 11),
            ] + week
        }
    }

    static func container(_ workout: Workout, goals: [GoalRecord]? = nil) throws -> ModelContainer {
        try F.container(records(workout), readiness: 72, goals: goals ?? [GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)])
    }

    static func model(_ container: ModelContainer, id: Int64 = F.garminId) -> DetailedAnalysisModel {
        DetailedAnalysisModel(activityId: id, goalEntries: [], plannedMeters: nil, context: container.mainContext)
    }

    static func measured(_ record: ActivityRecord, effect: Double?, zones: [Double]) -> ActivityRecord {
        record.aerobicTrainingEffect = effect
        record.zoneSeconds = zones
        return record
    }

    static func plain(_ model: DetailedAnalysisModel, blocks: Bool = true) -> String {
        let written = WrittenAnalysis.resolve(gemini: nil, apple: [:], drafts: model.drafts)
        let sections = written.sections.map { item in
            "## " + (NarrativeDraftConstants.sectionTitles[item.section.kind] ?? "") + "\n" + ([item.section.text] + item.section.steps.map { "- \($0.title): \($0.text)" }).filter { !$0.isEmpty }.joined(separator: "\n")
        }
        let parts = blocks ? model.blocks.map { block in "### \(block.title)\n" + (written.parts[block.id] ?? []).map { "\($0.part.title) | \($0.part.text)" }.joined(separator: "\n") } : []
        return (sections + parts).joined(separator: "\n\n")
    }
}
