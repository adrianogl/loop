import Foundation
import LoopCore

public struct TrainerClosingState: Codable, Sendable, Equatable {
    public var heldLongs: [String: Double]
    public var skippedLongs: [String: String]
    public var earlyLightWeeks: [String: TrainerLightKind]
    public var calmWeeks: [String]
    public var fatigueWeeks: [String: Double]
    public var longStage: Int
    public var longStageStreak: Int
    public var longStageMisses: Int
    public var longStageScale: Int?
    public var cappedLongs: [String: Double]?
    public var runs: [Int64]?
    public var longFinish: TrainerLongFinish?
    public var longFinishMisses: Int?
    public var comeback: TrainerComeback?
    public var endedByHand: Bool?

    public init(_ plan: TrainerPlan, runs: [Int64]? = nil) {
        heldLongs = Dictionary(uniqueKeysWithValues: plan.heldLongs.map { ($0.key.iso, $0.value) })
        skippedLongs = Dictionary(uniqueKeysWithValues: plan.skippedLongs.map { ($0.key.iso, $0.value.iso) })
        earlyLightWeeks = Dictionary(uniqueKeysWithValues: plan.earlyLightWeeks.map { ($0.key.iso, $0.value) })
        calmWeeks = plan.calmWeeks.map(\.iso)
        fatigueWeeks = Dictionary(uniqueKeysWithValues: plan.fatigueWeeks.map { ($0.key.iso, $0.value) })
        longStage = plan.longStage
        longStageStreak = plan.longStageStreak
        longStageMisses = plan.longStageMisses
        longStageScale = TrainerEngineConstants.longStageCount
        cappedLongs = Dictionary(uniqueKeysWithValues: plan.cappedLongs.map { ($0.key.iso, $0.value) })
        self.runs = runs
        comeback = plan.comeback
        if plan.cycle != nil {
            longFinish = plan.longPlan.finish
            longFinishMisses = plan.longFinishMisses
        }
    }

    func apply(to plan: inout TrainerPlan) {
        applyLong(to: &plan)
        plan.earlyLightWeeks = Self.days(earlyLightWeeks)
        plan.calmWeeks = calmWeeks.compactMap(Day.init(iso:))
        plan.fatigueWeeks = Self.days(fatigueWeeks)
        plan.comeback = comeback
    }

    func applyLong(to plan: inout TrainerPlan) {
        plan.heldLongs = Self.days(heldLongs)
        plan.skippedLongs = Dictionary(skippedLongs.compactMap { key, value in
            guard let day = Day(iso: key), let week = Day(iso: value) else { return nil }
            return (day, week)
        }, uniquingKeysWith: { first, _ in first })
        plan.longStage = currentLongStage
        plan.longStageStreak = currentLongStageStreak
        plan.longStageMisses = longStageMisses
        plan.cappedLongs = Self.days(cappedLongs ?? [:])
        if let longFinish {
            plan.longFinish = longFinish
            plan.longFinishMisses = longFinishMisses ?? 0
        }
    }

    var currentLongStage: Int {
        longStageScale == nil ? TrainerEngine.convertedLongStage(longStage) : longStage
    }

    var currentLongStageStreak: Int {
        longStageScale == nil ? 0 : longStageStreak
    }

    private static func days<Value>(_ values: [String: Value]) -> [Day: Value] {
        Dictionary(values.compactMap { key, value in Day(iso: key).map { ($0, value) } }, uniquingKeysWith: { first, _ in first })
    }
}
