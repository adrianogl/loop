import Foundation
import Metrics
import WorkoutAnalysis

struct RacePageFacts: Equatable, Sendable {
    var climbs: [Int: Double] = [:]
    var heartRates: [Int: Double] = [:]
    var sharesRun = false
    var sharesPrediction = false
    var sharesRecord = false
    var isRecent = false
}

extension PageSource {
    private typealias C = RacePageConstants

    static func race(_ summary: CompletedRaceSummary, extra: RacePageFacts) -> PageSource {
        let phases = phases(summary, climbs: extra.climbs)
        let headline = RacesText.completedHeadline(summary)
        var source = PageSource(
            kind: .race, key: summary.info.id.uuidString, version: version(summary),
            canSend: extra.sharesRun && summary.resultSeconds != nil && phases.count > 1, isBackfill: !extra.isRecent
        )
        source.parts = [PagePart(key: C.summary, guide: C.summaryGuide, draft: summaryDraft(summary, headline: headline))] + phases.map { reading in
            let title = C.phaseTitles[reading.phase] ?? ""
            let guide = reading.first == reading.last
                ? String(format: C.singlePhaseGuideFormat, title, reading.first) : String(format: C.phaseGuideFormat, title, reading.first, reading.last)
            return PagePart(key: reading.id, guide: guide, draft: phaseDraft(reading, splits: summary.splits))
        }
        source.facts = facts(summary, phases: phases, extra: extra)
        return source
    }

    static func phases(_ summary: CompletedRaceSummary, climbs: [Int: Double]) -> [RacePhaseReading] {
        RacePhaseReading.make(summary.splits, climbs: climbs, goalPace: goalPace(summary))
    }

    static func goalPace(_ summary: CompletedRaceSummary) -> Double? {
        summary.goalSeconds.flatMap { summary.info.distance > 0 ? $0 / (summary.info.distance / RacesConstants.metersPerKm) : nil }
    }

    private static func version(_ summary: CompletedRaceSummary) -> String {
        let times = [summary.resultSeconds, summary.goalSeconds].map { $0.map { String(Int($0.rounded())) } ?? "" }
        return (times + summary.splits.map { String(Int($0.pace.rounded())) }).joined(separator: "|")
    }

    private static func summaryDraft(_ summary: CompletedRaceSummary, headline: (primary: String, secondary: String?)) -> String {
        let full = summary.splits.filter { $0.distance >= RacesConstants.metersPerKm * RaceLessonConstants.fullSplitRatio }
        let extremes = [
            full.min { $0.pace < $1.pace }.map { String(format: C.extremesFormat, $0.index + 1, RacesText.paceText($0.pace)) },
            full.max { $0.pace < $1.pace }.map { String(format: C.slowestFormat, $0.index + 1, RacesText.paceText($0.pace)) },
        ]
        return ([headline.secondary ?? headline.primary] + (full.count > 1 ? extremes : [])).compactMap { $0 }.joined(separator: " ")
    }

    private static func phaseDraft(_ reading: RacePhaseReading, splits: [RaceSplit]) -> String {
        guard let gap = reading.paceGap, let gain = reading.gain else {
            let slowest = splits.filter { (reading.first...reading.last).contains($0.index + 1) }.max { $0.pace < $1.pace }
            return slowest.map { String(format: C.slowestFormat, $0.index + 1, RacesText.paceText($0.pace)) } ?? ""
        }
        guard abs(gap) >= C.sameSeconds else { return C.onGoalDraft }
        return String(format: gap > 0 ? C.fasterFormat : C.slowerFormat, Int(abs(gap).rounded()), seconds(gain))
    }

    private static func facts(_ summary: CompletedRaceSummary, phases: [RacePhaseReading], extra: RacePageFacts) -> [String] {
        let distance = summary.info.distance
        var facts: [String?] = [
            String(format: C.raceFormat, RacesText.distanceText(distance)),
            summary.resultSeconds.map { String(format: C.resultFormat, WorkoutFormat.clock($0), RacesText.goalPaceText(goalSeconds: $0, distance: distance)) },
            summary.goalSeconds.map { String(format: C.goalFormat, WorkoutFormat.clock($0), RacesText.goalPaceText(goalSeconds: $0, distance: distance)) },
            summary.resultVsGoalPhrase.map { $0 + "." },
            extra.sharesPrediction ? summary.eveSeconds.map { String(format: C.eveFormat, WorkoutFormat.clock($0)) } : nil,
            extra.sharesPrediction ? summary.resultVsEvePhrase.map { $0 + "." } : nil,
            extra.sharesRecord && summary.isPR ? C.personalRecord : nil,
        ]
        facts += summary.splits.map { split in
            String(format: C.splitFormat, split.index + 1, [
                RacesText.paceText(split.pace), extra.sharesPrediction ? split.planned.map { String(format: C.plannedFormat, RacesText.paceText($0)) } : nil,
                extra.climbs[split.index + 1].flatMap { $0 >= C.minimumClimb ? String(format: C.climbFormat, Int($0.rounded())) : nil },
                extra.heartRates[split.index + 1].map { String(format: C.heartRateFormat, Int($0.rounded())) },
            ].compactMap { $0 }.joined(separator: C.separator)) + "."
        }
        facts += phases.flatMap { reading -> [String?] in
            let title = C.phaseTitles[reading.phase] ?? ""
            let pace = RacesText.paceText(reading.pace)
            return [
                reading.first == reading.last ? String(format: C.singlePhaseFormat, title, reading.first, pace) : String(format: C.phaseFormat, title, reading.first, reading.last, pace),
                reading.gain.map { gain in
                    abs(gain) < C.sameSeconds ? String(format: C.evenFormat, title) : String(format: gain > 0 ? C.gainFormat : C.lossFormat, title, seconds(gain))
                },
                reading.paceGap.flatMap { abs($0) < C.sameSeconds ? nil : title + ": " + phaseDraft(reading, splits: summary.splits) },
                reading.climb.flatMap { $0 >= C.minimumClimb ? String(format: C.phaseClimbFormat, title, Int($0.rounded())) : nil },
            ]
        }
        return facts.compactMap { $0 }
    }

    private static func seconds(_ value: Double) -> String {
        let value = abs(value).rounded()
        return value < 60 ? "\(Int(value)) s" : WorkoutFormat.clock(value)
    }
}
