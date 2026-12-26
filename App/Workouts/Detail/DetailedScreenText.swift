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
    private static let directions: [DetailedMetricKind: String] = [.pace: "↑\u{FE0E} mais rápido", .heartRate: "↑\u{FE0E} maior", .distance: "↑\u{FE0E} mais longo"]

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
        let format = main?.title ?? DetailedNarrativeSource.format(source.blocks, kilometers: source.analysis.current.kilometers)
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

    static func series(_ analysis: DetailedAnalysis, kind: DetailedMetricKind) -> DetailedSimilarSeries {
        let runs = (analysis.similar + [analysis.current]).filter { $0.value(kind) != nil }
        let points = runs.enumerated().map { index, run in
            let amount = run.value(kind) ?? 0
            return DetailedSimilarPoint(
                id: run.activityId, position: index, dateLabel: run.day.dayMonth, value: kind == .pace ? -amount : amount,
                valueLabel: value(amount, kind: kind), isCurrent: run.activityId == analysis.current.activityId, isOutlier: run.isOutlier
            )
        }
        let average = analysis.comparison?.metric(kind)?.average
        return DetailedSimilarSeries(
            points: points, average: average.map { kind == .pace ? -$0 : $0 }, averageLabel: average.map { "tracejado: média \(value($0, kind: kind))" },
            direction: directions[kind] ?? "", outlierNote: outlierNote(points.filter(\.isOutlier))
        )
    }

    static func spoken(_ point: DetailedSimilarPoint) -> String {
        [point.dateLabel, point.isCurrent ? "este treino" : nil, point.valueLabel, point.isOutlier ? "fora do padrão" : nil].compactMap { $0 }.joined(separator: ", ")
    }

    static func pauses(_ analysis: DetailedAnalysis) -> String? {
        analysis.finding(.pauses) == nil ? pauses(analysis.pauseKilometers) : nil
    }

    static func climbs(_ rows: [DetailedKilometer]) -> [String] {
        rows.filter(\.isClimb).prefix(DetailedScreenConstants.climbsListed).map { row in
            "km \(row.id), subida de \(Int(row.split.climb.rounded())) m: \(WorkoutFormat.clock(row.split.paceSeconds)), igual a \(WorkoutFormat.clock(row.split.levelPace)) no plano"
        }
    }

    static func spoken(_ row: DetailedKilometer) -> String {
        [
            "km \(row.id)", WorkoutFormat.clock(row.split.paceSeconds) + "/km", row.split.heartRate.map { "FC \(Int($0.rounded()))" },
            row.isClimb ? "subida" : nil,
        ].compactMap { $0 }.joined(separator: ", ")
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
            if let planned = metric.planned { return "\(GoalsText.kilometers(planned)) no plano" }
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

    private static func pauses(_ marks: [Double]) -> String? {
        guard !marks.isEmpty else { return nil }
        let kilometers = marks.map { Int($0) + 1 }.reduce(into: [Int]()) { if $0.last != $1 { $0.append($1) } }
        return kilometers.count == 1 ? "Pausa no km \(kilometers[0])." : "Pausas nos km \(list(kilometers))."
    }

    private static func list(_ values: [Int]) -> String {
        values.map(String.init).formatted(.list(type: .and).locale(WorkoutFormat.locale))
    }
}
