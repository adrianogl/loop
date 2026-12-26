import Foundation
import Insights
import WorkoutAnalysis

enum DetailedWorkedText {
    private typealias C = DetailedWorkedConstants

    static func paragraphs(_ source: DetailedNarrativeSource) -> [String] {
        let purpose = source.purpose.map { String(format: C.purposeFormat, C.names[source.analysis.kind] ?? C.anyName, $0.prefix(1).lowercased() + $0.dropFirst()) }
        return [[purpose, time(source)].compactMap { $0 }, [effect(source.effect)].compactMap { $0 }].joinedSentences
    }

    static func level(_ effect: Double) -> String {
        WorkoutDetailConstants.effectLevels[min(max(Int(effect), 0), WorkoutDetailConstants.effectLevels.count - 1)]
    }

    private static func time(_ source: DetailedNarrativeSource) -> String? {
        let zones = source.effect?.highZoneSeconds.map { $0.rounded() >= 1 ? WorkoutFormat.clock($0) : nil }
        if let work = DetailedNarrativeWork(source.blocks) {
            let countsTowardPurpose = source.purpose != nil && [.tempo, .intervals].contains(source.analysis.kind)
            let clock = WorkoutFormat.clock(work.seconds)
            let time = countsTowardPurpose ? String(format: work.count == 1 ? C.singleFormat : C.workFormat, clock, work.part) : String(format: C.aloneFormat, clock)
            return [time, zones.map { $0.map { String(format: C.wholeZonesFormat, $0) } ?? C.wholeNoZones }].compactMap { $0 }.joined(separator: " ")
        }
        return source.seconds.map { String(format: C.runningFormat, WorkoutFormat.clock($0)) + (zones.map { $0.map { String(format: C.zonesFormat, $0) } ?? C.noZones } ?? "") + C.period }
    }

    private static func effect(_ effect: TrainingEffectData?) -> String? {
        effect?.aerobic.map { value in
            let level = level(value)
            return String(format: C.effectFormat, TodayText.decimal(value, fractionDigits: 1)) + (C.effectRanges[level] ?? String(format: C.effectLevelFormat, level))
        }
    }
}
