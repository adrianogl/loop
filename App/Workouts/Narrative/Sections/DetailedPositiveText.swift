import Foundation
import Insights

enum DetailedPositiveText {
    private typealias C = DetailedPositiveConstants

    static func paragraphs(_ source: DetailedNarrativeSource) -> [String] {
        let items = [regular(source), longest(source), NarrativeNote.continuous(source.analysis)?.text, distance(source)].compactMap { $0 }
        return [Array(items.prefix(C.maxItems))].joinedSentences
    }

    private static func regular(_ source: DetailedNarrativeSource) -> String? {
        guard let main = source.blocks.mainSeries else { return steady(source.analysis) }
        if main.reps.count == 1 { return single(main, isOnly: source.blocks.filter { $0.role == .series }.count == 1) }
        guard let regular = DetailedSeriesMath.regular(main), let spread = DetailedSeriesMath.spread(regular.reps) else { return nil }
        guard main.asksPace else { return String(format: C.heartRateFormat, regular.reps.count, main.pluralNoun) }
        let range = spread == 0 ? C.sameRange : String(format: C.rangeFormat, spread)
        return String(format: regular.skipsFirst ? C.withoutFirstFormat : C.regularFormat, regular.skipsFirst ? main.noun : "\(regular.reps.count) \(main.pluralNoun)", range, regular.reps.count)
    }

    private static func single(_ block: DetailedBlock, isOnly: Bool) -> String? {
        guard isOnly, block.asksPace, let rep = block.reps.first, rep.isOnTarget, let laps = DetailedNarrativeLaps(rep), laps.shape == .steady || laps.staysInTarget else { return nil }
        return String(format: C.singleFormat, block.noun)
    }

    private static func steady(_ analysis: DetailedAnalysis) -> String? {
        guard DetailedNarrativeRunning.shape(analysis) == .steady else { return nil }
        let paces = analysis.splits.dropFirst().map { Int($0.paceSeconds.rounded()) }
        guard let fast = paces.min(), let slow = paces.max(), slow - fast < Int(DetailedNarrativeFallbackConstants.maximumKilometerRange) else { return nil }
        return slow == fast ? C.steadySame : String(format: C.steadyFormat, slow - fast)
    }

    private static func longest(_ source: DetailedNarrativeSource) -> String? {
        let noun = DetailedKindNoun.of(source.analysis.kind)
        return source.longestGainKilometers.map {
            String(format: C.longestFormat, noun.form("os seus", "as suas"), noun.plural, source.analysis.windowDays, TodayText.decimal($0, fractionDigits: 1))
        }
    }

    private static func distance(_ source: DetailedNarrativeSource) -> String? {
        guard source.blocks.mainSeries == nil, source.analysis.finding(.completion) == nil, let metric = source.analysis.comparison?.metric(.distance), metric.tone == .better, let planned = metric.planned else { return nil }
        let (asked, done) = (TodayText.decimal(planned, fractionDigits: 1), TodayText.decimal(metric.done ?? metric.value, fractionDigits: 1))
        return asked == done ? String(format: C.fullDistanceFormat, asked) : String(format: C.distanceFormat, asked, done)
    }
}
