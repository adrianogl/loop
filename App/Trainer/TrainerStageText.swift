import Foundation
import Insights
import LoopCore

enum TrainerStageText {
    private typealias C = TrainerStageConstants

    static func rows(_ rows: [TrainerStepRow], bands: [TrainerZoneBand]) -> [TrainerStageRow] {
        var result: [TrainerStageRow] = []
        var index = 0
        while index < rows.count {
            let row = rows[index]
            guard row.isHeader else {
                result.append(stage(row, bands: bands))
                index += 1
                continue
            }
            let nested = Array(rows[(index + 1)...].prefix(while: \.isNested))
            let works = nested.filter { !isRest($0) }
            if works.count == 1, let work = works.first {
                result.append(series(count: row.title, work: work, rest: nested.first(where: isRest), bands: bands))
                index += 1 + nested.count
            } else {
                result.append(TrainerStageRow(id: row.id, kind: row.kind, title: row.title, isHeader: true))
                index += 1
            }
        }
        return result
    }

    private static func isRest(_ row: TrainerStepRow) -> Bool {
        row.kind == .recovery
    }

    private static func series(count: String, work: TrainerStepRow, rest: TrainerStepRow?, bands: [TrainerZoneBand]) -> TrainerStageRow {
        var stage = stage(work, bands: bands)
        let parts = parts(work)
        let size = parts.distance ?? ""
        let name = C.seriesNames[work.title] ?? C.listSeparator + work.title.lowercased()
        stage.title = count.replacingOccurrences(of: C.times, with: " \(C.times) ") + size + name
        let each = parts.pace == nil || size != C.oneKilometer ? work.subtitle : nil
        stage.isNested = false
        if rest?.title == TrainerHillsText.walkTitle { stage.zone = C.hillZone }
        stage.detail = joined([zone(work), each.map { $0.contains(C.each) || work.time == nil ? $0 : $0 + C.each }, rest.map { restText($0, after: work) }])
        return stage
    }

    private static func restText(_ rest: TrainerStepRow, after work: TrainerStepRow) -> String {
        let parts = parts(rest)
        if rest.title == TrainerText.longBlockPauseTitle { return String(format: C.longPauseFormat, rest.detail) }
        if let distance = parts.distance, !distance.contains(C.clockMark) {
            if rest.title == TrainerHillsText.walkTitle { return String(format: C.hillWalkFormat, distance) }
            if work.title == C.hillName { return String(format: C.hillJogFormat, distance) }
            return String(format: C.jogBetweenFormat, distance) + (parts.pace.map { String(format: C.atPaceFormat, $0) } ?? "")
        }
        return String(format: rest.title == TrainerText.movingPauseTitle ? C.movingBetweenFormat : C.restBetweenFormat, rest.detail)
    }

    private static func stage(_ row: TrainerStepRow, bands: [TrainerZoneBand]) -> TrainerStageRow {
        if row.isTurn { return TrainerStageRow(id: row.id, kind: row.kind, title: row.title, value: row.detail, isTurn: true) }
        let parts = parts(row)
        let isPause = isRest(row) && (parts.distance?.contains(C.clockMark) ?? false)
        let band = row.zone.flatMap { zone in bands.first { $0.zone == zone } }
        let subtitles = row.subtitle?.components(separatedBy: C.partSeparator) ?? []
        let heartRate = subtitles.first { $0.hasPrefix(C.heartRatePrefix) } ?? ZoneText.heartRate(band).map { C.heartRatePrefix + $0 }
        let duration = row.time.map { RunTimeText.range($0) } ?? subtitles.first { !$0.hasPrefix(C.heartRatePrefix) }
        return TrainerStageRow(
            id: row.id, kind: row.kind,
            title: [row.title, isPause ? nil : parts.distance].compactMap { $0 }.joined(separator: C.listSeparator),
            detail: joined([zone(row), duration]),
            value: parts.pace ?? (isPause ? parts.distance : nil),
            valueDetail: heartRate, zone: row.zone, course: row.course, isNested: row.isNested
        )
    }

    private static func zone(_ row: TrainerStepRow) -> String? {
        row.zone.map(ZoneText.short)
    }

    private static func joined(_ parts: [String?]) -> String? {
        let present = parts.compactMap { $0 }.filter { !$0.isEmpty }
        return present.isEmpty ? nil : present.joined(separator: C.partSeparator)
    }

    private static func parts(_ row: TrainerStepRow) -> (distance: String?, pace: String?) {
        let items = row.detail.components(separatedBy: C.partSeparator).filter { !$0.isEmpty }
        let isPace: (String) -> Bool = { $0.contains(C.paceUnit) || (row.kind != .recovery && $0.contains(C.clockMark)) }
        return (items.first { !isPace($0) }, items.first(where: isPace)?.replacingOccurrences(of: C.paceUnit, with: ""))
    }
}
