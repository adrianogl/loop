import Foundation
import Insights
import WorkoutAnalysis

enum DetailedNarrativeFallback {
    private typealias C = DetailedNarrativeFallbackConstants

    static func summary(_ source: DetailedNarrativeSource) -> String {
        let sentences = DetailedNarrativeWork(source.blocks).map { work($0, analysis: source.analysis, blocks: source.blocks) } ?? running(source)
        return (sentences + [highlight(source)].compactMap { $0 }).joined(separator: " ")
    }

    static func text(_ block: DetailedBlock) -> String {
        guard block.role == .series else { return easy(block) }
        return block.reps.count > 1 ? DetailedNarrativeSeries.text(block) : single(block)
    }

    private static func running(_ source: DetailedNarrativeSource) -> [String] {
        let analysis = source.analysis
        let fade = analysis.fadeKm.map { String(format: DetailedNarrativeRunning.descentHidesFade(analysis) ? C.fadeDescentReadingFormat : C.fadeReadingFormat, $0) }
        let descent = DetailedNarrativeRunning.halves(analysis)?.descentHelps == true ? C.descentReading : nil
        return [DetailedNarrativeRunning.total(source), fade ?? DetailedNarrativeRunning.shape(analysis).flatMap { C.runningReadings[$0] } ?? descent].compactMap { $0 }
    }

    private static func highlight(_ source: DetailedNarrativeSource) -> String? {
        guard let averages = source.averages else { return nil }
        guard let metric = averages.highlight, let difference = metric.difference.map({ Int($0.rounded()) }) else {
            return averages.metrics.contains { $0.kind == .pace && $0.average != nil } && averages.metrics.contains { $0.kind == .heartRate && $0.average != nil } ? C.highlightNone : nil
        }
        let words = metric.kind == .pace ? C.highlightPace : C.highlightHeartRate
        return String(format: difference < 0 ? words.lower : words.higher, metric.kind == .pace ? WorkoutFormat.paceGap(difference) : "\(abs(difference))")
    }

    private static func work(_ work: DetailedNarrativeWork, analysis: DetailedAnalysis, blocks: [DetailedBlock]) -> [String] {
        let series = blocks.filter { $0.role == .series }
        let main = series.max { $0.meters < $1.meters }
        var totals = String(
            format: C.workFormat, kilometers(analysis.current.kilometers), kilometers(work.meters / WorkoutConstants.metersPerKilometer), work.part,
            WorkoutFormat.clock(analysis.current.pace ?? work.pace)
        )
        if let heartRate = analysis.current.heartRate { totals += String(format: C.workHeartRateFormat, Int(heartRate.rounded())) }
        let abandoned = [series.last, main].compactMap { $0 }.first(where: \.abandonsLast)
        var sentences = [abandoned.map(DetailedNarrativeSeries.abandoned) ?? main.flatMap(reading), totals + C.period].compactMap { $0 }
        if work.hasTarget, work.count > 1 { sentences.append(hits(series.flatMap(\.reps), noun: work.noun)) }
        return sentences
    }

    private static func reading(_ block: DetailedBlock) -> String? {
        let isSingle = block.reps.count == 1
        guard let shape = isSingle ? DetailedNarrativeLaps(block.reps[0])?.shape : DetailedPaceReading(block.reps.filter(\.isFinished))?.shape, let format = C.readings[shape] else { return nil }
        return String(format: format, String(format: isSingle ? C.readingOneFormat : C.readingManyFormat, isSingle ? block.noun : block.pluralNoun))
    }

    private static func hits(_ reps: [DetailedRep], noun: String) -> String {
        let done = reps.filter(\.isOnTarget).count
        if done == 0 { return String(format: C.hitNoneFormat, reps.count, noun) }
        if done == reps.count { return String(format: C.hitAllFormat, done, noun, tolerance(reps)) }
        return String(format: C.hitFormat, done, reps.count, noun, done == 1 ? C.stayedOne : C.stayedMany, tolerance(reps))
    }

    private static func tolerance(_ reps: [DetailedRep]) -> String {
        reps.contains { $0.place == .slightlyFaster } ? C.hitTolerance : ""
    }

    private static func easy(_ block: DetailedBlock) -> String {
        guard block.meters > 0, let pace = block.pace else {
            return block.strides.map { String(format: C.onlyStridesFormat, $0) } ?? ""
        }
        var text = String(format: C.easyFormat, WorkoutFormat.blockDistance(block.meters), WorkoutFormat.clock(pace))
        if let heartRate = block.heartRate { text += String(format: C.easyHeartRateFormat, heartRate) }
        guard let strides = block.strides else { return text + C.period }
        return text + C.period + " " + String(format: C.easyStridesFormat, strides)
    }

    private static func single(_ block: DetailedBlock) -> String {
        guard let pace = block.pace, let rep = block.reps.first else { return "" }
        var text = String(format: C.singleFormat, WorkoutFormat.blockDistance(block.meters), WorkoutFormat.clock(pace))
        if block.target != nil { text += rep.place.flatMap { C.placeSuffixes[$0] } ?? "" }
        if let heartRate = block.heartRate { text += String(format: C.easyHeartRateFormat, heartRate) }
        return ([text + C.period] + (DetailedNarrativeLaps(rep)?.sentences ?? [])).joined(separator: " ")
    }

    private static func kilometers(_ value: Double) -> String { TodayText.decimal(value, fractionDigits: 1) }
}
