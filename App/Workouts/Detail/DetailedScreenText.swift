import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

enum DetailedScreenText {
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
        guard compared > 0 else { return head + " Sem \(noun.plural) para comparar nos últimos \(analysis.windowDays) dias." }
        return head + " \(noun.form("Comparado", "Comparada")) com \(compared) \(compared == 1 ? noun.singular : noun.plural) dos últimos \(analysis.windowDays) dias."
    }

    static func similarTitle(_ kind: RunKind) -> String {
        let noun = DetailedKindNoun.of(kind)
        return String(format: DetailedScreenConstants.similarTitleFormat, noun.form("os", "as"), noun.plural)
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
                id: run.activityId, position: index, dateLabel: "\(run.day.day)/\(run.day.month)", value: kind == .pace ? -amount : amount,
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

    static func legend(_ rows: [DetailedKilometer], analysis: DetailedAnalysis) -> [DetailedKilometerLegend] {
        guard let work = analysis.work else { return [] }
        let zone = rows.first { $0.segment == .work }?.zone
        return [
            (easy("aquecimento", blocks: work.blocks.filter { $0.kind == .warmup }), rows.first { $0.segment == .warmup }?.zone),
            (blocks(work.active), zone),
            (easy("desaquecimento", blocks: work.blocks.filter { $0.kind == .cooldown }), rows.first { $0.segment == .cooldown }?.zone),
        ].enumerated().compactMap { index, item in item.0.map { DetailedKilometerLegend(id: index, text: $0, zone: item.1) } }
    }

    static func notes(_ rows: [DetailedKilometer], analysis: DetailedAnalysis) -> [String] {
        [breaks(rows.filter(\.hasBreak).map(\.id)), analysis.work == nil && analysis.finding(.pauses) == nil ? pauses(analysis.pauseKilometers) : nil].compactMap { $0 }
    }

    static func climbs(_ rows: [DetailedKilometer]) -> [String] {
        rows.filter(\.isClimb).prefix(DetailedScreenConstants.climbsListed).map { row in
            "km \(row.id), subida de \(Int(row.split.climb.rounded())) m: \(WorkoutFormat.clock(row.split.paceSeconds)), igual a \(WorkoutFormat.clock(row.split.levelPace)) no plano"
        }
    }

    static func spoken(_ row: DetailedKilometer) -> String {
        [
            "km \(row.id)", WorkoutFormat.clock(row.split.paceSeconds) + "/km", row.split.heartRate.map { "FC \(Int($0.rounded()))" },
            row.segment.map { ["aquecimento", "bloco", "desaquecimento"][$0 == .warmup ? 0 : $0 == .work ? 1 : 2] }, row.isClimb ? "subida" : nil,
        ].compactMap { $0 }.joined(separator: ", ")
    }

    private static func kilometers(_ value: Double) -> String {
        TodayText.decimal(value, fractionDigits: 1)
    }

    private static func status(_ metric: DetailedMetric) -> String? {
        switch metric.kind {
        case .pace:
            guard let gap = metric.difference.map({ Int($0.rounded()) }) else { return nil }
            return gap == 0 ? "igual à média" : gap > 0 ? "\(gap) s mais lento" : "\(-gap) s mais rápido"
        case .heartRate:
            guard let gap = metric.difference.map({ Int($0.rounded()) }) else { return nil }
            return gap == 0 ? "igual à média" : gap > 0 ? "\(gap) bpm acima" : "\(-gap) bpm abaixo"
        case .distance:
            if let planned = metric.planned { return "\(GoalsText.kilometers(planned)) no plano" }
            return metric.average.map { "\(kilometers($0)) de média" }
        }
    }

    private static func outlierNote(_ points: [DetailedSimilarPoint]) -> String? {
        guard let first = points.first else { return nil }
        guard points.count > 1 else { return "\(first.dateLabel) (\(first.valueLabel)) está fora do padrão e não entra na média." }
        return "\(points.map(\.dateLabel).formatted(.list(type: .and).locale(WorkoutFormat.locale))) estão fora do padrão e não entram na média."
    }

    private static func easy(_ name: String, blocks: [WorkoutBlock]) -> String? {
        let meters = blocks.reduce(0) { $0 + $1.distance }
        let seconds = blocks.reduce(0) { $0 + $1.seconds }
        guard meters > 0, seconds > 0 else { return nil }
        return "\(name) \(WorkoutFormat.clock(seconds * WorkoutConstants.metersPerKilometer / meters))"
    }

    private static func blocks(_ blocks: [WorkoutBlock]) -> String? {
        let paces = blocks.filter { !$0.strides }.compactMap(\.avgSpeed).filter { $0 > 0 }.map { WorkoutConstants.metersPerKilometer / $0 }
        guard let fastest = paces.min(), let slowest = paces.max() else { return nil }
        guard paces.count > DetailedScreenConstants.blocksListed else { return "blocos " + paces.map(WorkoutFormat.clock).joined(separator: ", ") }
        return "\(paces.count) blocos de \(WorkoutFormat.clock(fastest)) a \(WorkoutFormat.clock(slowest))"
    }

    private static func breaks(_ kilometers: [Int]) -> String? {
        guard let first = kilometers.first else { return nil }
        if kilometers.count == 1 { return "O km \(first) tem a troca de bloco no meio, por isso sai mais lento." }
        guard kilometers.count <= DetailedScreenConstants.breaksListed else { return "Os km com troca de bloco no meio saem mais lentos." }
        return "Os km \(list(kilometers)) têm a troca de bloco no meio, por isso saem mais lentos."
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
