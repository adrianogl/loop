import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

enum DetailedScreenText {
    private typealias C = DetailedScreenConstants

    static let metricTitles: [DetailedMetricKind: String] = [.pace: "Pace", .heartRate: "FC", .distance: "Distância"]
    static let kilometerPace = "Ritmo"
    static let kilometerHeartRate = "FC"
    private static let blockCaptions: [DetailedMetricKind: String] = [.pace: "pace nos blocos", .heartRate: "FC nos blocos", .distance: "distância"]
    private static let runCaptions: [DetailedMetricKind: String] = [.pace: "pace", .heartRate: "FC média", .distance: "distância"]
    private static let directions: [DetailedMetricKind: String] = [.pace: "Acima da linha é mais rápido.", .heartRate: "Acima da linha é FC maior.", .distance: "Acima da linha é mais longo."]
    private static let units: [DetailedMetricKind: String] = [.pace: "/km", .heartRate: " bpm", .distance: " km"]

    static func caption(_ analysis: DetailedAnalysis, title: String) -> String {
        let noun = DetailedKindNoun.of(analysis.kind)
        let kilometers = kilometers(analysis.current.kilometers)
        let bare = title.replacing(/\s+\d+([.,]\d+)?\s*km$/, with: "")
        let name = analysis.plannedMeters != nil && !bare.isEmpty ? bare : "\(noun.singular.prefix(1).uppercased())\(noun.singular.dropFirst()) de \(kilometers) km"
        let head = "\(name), \(analysis.current.day.day) de \(TodayConstants.months[analysis.current.day.month - 1])."
        let compared = analysis.compared.count
        guard compared > 0 else {
            return head + " Sem \(noun.plural) \(analysis.sameKind.isEmpty ? "para comparar" : "de formato parecido") nos últimos \(analysis.windowDays) dias."
        }
        return head + " \(noun.form("Comparado", "Comparada")) com \(compared) \(compared == 1 ? noun.singular : noun.plural) dos últimos \(analysis.windowDays) dias."
    }

    static func rows(_ source: DetailedNarrativeSource) -> [DetailedComparedRow] {
        guard !source.compared.isEmpty, let pace = source.analysis.current.pace else { return [] }
        let main = source.blocks.mainSeries
        let format = main?.title ?? DetailedNarrativeSource.format(source.blocks, kilometers: source.analysis.current.kilometers, strides: DetailedNarrativeSource.stridesWord(source.analysis))
        let current = DetailedComparedRow(
            id: source.analysis.current.activityId, title: String(format: C.currentRowFormat, format), pace: WorkoutFormat.clock(pace),
            heartRate: source.analysis.current.heartRate.map { value($0, kind: .heartRate) }, isCurrent: true, isOtherFormat: false
        )
        return [current] + source.compared.map { run in
            let format = run.repeats.flatMap { count in run.size.map { count > 1 ? String(format: C.comparedRepeatsFormat, count, $0) : $0 } } ?? run.format
            return DetailedComparedRow(
                id: run.activityId, title: String(format: C.comparedRowFormat, run.day.day, TrainerConstants.monthShort[run.day.month - 1], format), pace: WorkoutFormat.clock(run.pace),
                heartRate: run.heartRate.map { value($0, kind: .heartRate) }, isCurrent: false, isOtherFormat: run.isOtherFormat
            )
        }
    }

    static func numbers(_ row: DetailedComparedRow) -> String {
        [row.pace + EvolutionConstants.perKilometerSuffix, row.heartRate.map { "FC \($0)" }].compactMap { $0 }.joined(separator: ", ")
    }

    static func spoken(_ row: DetailedComparedRow) -> String {
        [row.title, row.isOtherFormat ? C.otherFormat : nil, numbers(row)].compactMap { $0 }.joined(separator: ", ")
    }

    static func tile(_ metric: DetailedMetric, usesBlocks: Bool) -> DetailedMetricTile {
        DetailedMetricTile(
            id: metric.kind, caption: (usesBlocks ? blockCaptions : runCaptions)[metric.kind] ?? "", value: value(metric.value, kind: metric.kind),
            unit: metric.kind == .distance ? " km" : nil, status: status(metric), tone: metric.tone
        )
    }

    static func value(_ value: Double, kind: DetailedMetricKind) -> String {
        switch kind {
        case .pace: WorkoutFormat.clock(value)
        case .heartRate: "\(Int(value.rounded()))"
        case .distance: kilometers(value)
        }
    }

    static func series(_ analysis: DetailedAnalysis, kind: DetailedMetricKind, today: Day = .today()) -> DetailedSimilarSeries {
        let runs = (analysis.similar + [analysis.current]).filter { $0.value(kind) != nil }
        let average = analysis.comparison?.metric(kind)?.average
        let points = runs.enumerated().map { index, run in
            let amount = run.value(kind) ?? 0
            let isCurrent = run.activityId == analysis.current.activityId
            return DetailedSimilarPoint(
                id: run.activityId, position: index, dateLabel: isCurrent && run.day == today ? C.today : run.day.dayMonth, value: kind == .pace ? -amount : amount,
                valueLabel: value(amount, kind: kind), isCurrent: isCurrent, isOutlier: run.isOutlier,
                isAbove: average.map { kind == .pace ? amount <= $0 : amount >= $0 } ?? true
            )
        }
        return DetailedSimilarSeries(
            points: points, average: average.map { kind == .pace ? -$0 : $0 }, legend: average.map { legend($0, kind: kind, count: analysis.compared.count) },
            outlierNote: outlierNote(points.filter(\.isOutlier))
        )
    }

    private static func legend(_ average: Double, kind: DetailedMetricKind, count: Int) -> String {
        let amount = value(average, kind: kind) + (units[kind] ?? "")
        return count == 1 ? String(format: C.similarOneFormat, amount, directions[kind] ?? "") : String(format: C.similarAverageFormat, count, amount, directions[kind] ?? "")
    }

    static func spoken(_ point: DetailedSimilarPoint) -> String {
        [point.dateLabel, point.isCurrent ? "este treino" : nil, point.valueLabel, point.isOutlier ? "fora do padrão" : nil].compactMap { $0 }.joined(separator: ", ")
    }

    private static func kilometers(_ value: Double) -> String {
        TodayText.decimal(value, fractionDigits: 1)
    }

    private static func status(_ metric: DetailedMetric) -> String? {
        switch metric.kind {
        case .pace:
            guard let gap = metric.difference.map({ Int($0.rounded()) }) else { return nil }
            return gap == 0 ? "igual à média" : "\(paceGap(gap)) \(gap > 0 ? "mais lento" : "mais rápido")"
        case .heartRate:
            guard let gap = metric.difference.map({ Int($0.rounded()) }) else { return nil }
            return gap == 0 ? "igual à média" : gap > 0 ? "\(gap) bpm acima" : "\(-gap) bpm abaixo"
        case .distance:
            if let planned = metric.planned {
                let done = metric.done.flatMap { $0 == metric.value ? nil : "\(kilometers($0)) de " } ?? ""
                return "\(done)\(GoalsText.kilometers(planned)) no plano"
            }
            return metric.average.map { "\(kilometers($0)) de média" }
        }
    }

    private static func paceGap(_ gap: Int) -> String {
        abs(gap) < DetailedNarrativeFallbackConstants.secondsPerMinute ? "\(abs(gap)) s" : WorkoutFormat.paceGap(gap)
    }

    private static func outlierNote(_ points: [DetailedSimilarPoint]) -> String? {
        guard let first = points.first else { return nil }
        guard points.count > 1 else { return "\(first.dateLabel) (\(first.valueLabel)) está fora do padrão e não entra na média." }
        return "\(points.map(\.dateLabel).formatted(.list(type: .and).locale(WorkoutFormat.locale))) estão fora do padrão e não entram na média."
    }
}
