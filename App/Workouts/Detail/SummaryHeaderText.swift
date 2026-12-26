import Foundation
import LoopCore
import WorkoutAnalysis

enum SummaryHeaderText {
    private typealias C = SummaryHeaderConstants

    static func blocksResult(_ blocks: [WorkoutBlock]) -> String? {
        let main = blocks.filter { $0.kind == .active && !$0.strides && $0.status != .noTarget }
        guard main.count > 1 else { return nil }
        let done = main.filter(TargetFitBuilder.isOnTarget).count
        let noun = main.allSatisfy { $0.label.hasPrefix(WorkoutDetailConstants.repeatLabelPrefix) } ? BlockNamingConstants.repeatPlural : BlockNamingConstants.blockPlural
        let count = C.numberWords[main.count] ?? "\(main.count)"
        if done == main.count { return String(format: C.allOnTargetFormat, count, noun) }
        return done == 0 ? String(format: C.noneOnTargetFormat, count, noun) : String(format: C.someOnTargetFormat, done, main.count, noun)
    }

    static func doneTitle(_ title: String, meters: Double?, hasPrescription: Bool) -> String {
        guard hasPrescription, let meters, meters > 0 else { return title }
        let distance = title.firstRange(of: /\s*\b(\d+\s*[x×]\s*\d+([.,]\d+)?\s*(k?m)?|\d+([.,]\d+)?\s*k?m)\b/.ignoresCase())
        let base = distance.map { String(title[..<$0.lowerBound]) } ?? title
        guard !base.isEmpty, distance != nil || !base.contains(C.dateMark) else { return title }
        let name = base == C.vo2Name ? TrainerText.kindName(.vo2max) : base
        return "\(name) \(TrainerText.distance(meters))"
    }

    static func sentence(_ title: String) -> String {
        title.hasSuffix(C.period) ? title : title + C.period
    }

    static func numbers(_ summary: WorkoutSummary, plannedMeters: Double?, showsLoad: Bool = true, readiness: Int? = nil) -> [DSStatItem] {
        let distance = plannedMeters.map { String(format: C.distanceOfFormat, TrainerText.distance($0)) } ?? C.distance
        let list: [(String?, String)] = [
            (summary.distanceText.map { $0 + C.kilometerSuffix }, distance), (summary.durationText, C.duration), (summary.paceText.map(bare), C.pace),
            (summary.bestKilometerText, C.bestKilometer), (summary.averageHeartRateText, C.heartRate), (summary.maxHeartRateText, C.maxHeartRate),
            (summary.elevationText, C.elevation), (showsLoad ? summary.loadText : nil, C.watchLoad), (readiness.map(String.init), C.readiness),
        ]
        return list.compactMap { value, caption in value.map { DSStatItem(value: $0, caption: caption) } }
    }

    static func context(_ summary: WorkoutSummary, weather: RunWeather?, name: String?, isInPlan: Bool = false) -> String? {
        let place = [summary.place, summary.timeText, isInPlan ? nil : summary.kind?.lowercased()].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: C.listSeparator)
        let sentences = [weather.map(RunWeatherText.line), name, place.isEmpty ? nil : place, load(summary)].compactMap { $0 }
        return sentences.isEmpty ? nil : sentences.map(sentence).joined(separator: " ")
    }

    private static func load(_ summary: WorkoutSummary) -> String? {
        guard summary.loadText != nil, summary.loadCaption.hasPrefix(C.loadPrefix) else { return nil }
        return C.watchLoadSentence + summary.loadCaption.dropFirst(C.loadPrefix.count)
    }

    private static func bare(_ pace: String) -> String {
        pace.replacingOccurrences(of: WorkoutConstants.paceUnit, with: "")
    }
}
