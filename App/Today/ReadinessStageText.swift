import Foundation
import Metrics

enum ReadinessStageText {
    private typealias C = TodayConstants

    static func previewTitle(_ pending: [ReadinessComponent]) -> String {
        switch (pending.contains(.hrv), pending.contains(.sleep)) {
        case (true, true): "Faltam o HRV e o sono"
        case (false, true): "Falta o sono"
        default: "Falta o HRV"
        }
    }

    static func previewNote(_ pending: [ReadinessComponent], bodyBatteryMissing: Bool = false) -> String {
        let percent = pending.compactMap { C.previewWeightPercent[$0] }.reduce(0, +)
        if pending.count > 1 { return "HRV e sono valem \(percent)% da nota. Ela pode mudar bastante quando eles chegarem." }
        if pending.first == .sleep, bodyBatteryMissing { return "Sono e Body Battery somam \(percent + C.bodyBatteryWeightPercent)% da nota e ainda não chegaram." }
        if pending.first == .sleep { return "O sono vale \(percent)% da nota. Ela pode mudar quando ele chegar." }
        return "O HRV vale \(percent)% da nota. Ela pode mudar bastante quando ele chegar."
    }

    static func previewFoot(_ pending: [ReadinessComponent]) -> String {
        "A nota do dia sai quando \(names(pending)) \(pending.count > 1 ? "chegarem" : "chegar"), ou às 10h."
    }

    static func previewChange(from preview: Int, to score: Int, arrived: [ReadinessComponent]) -> String {
        let direction = score > preview ? "subiu" : "baixou"
        let verb = arrived.count > 1 ? "chegaram" : "chegou"
        return "Era \(preview) na prévia; \(names(arrived)) que \(verb) depois \(direction) a nota."
    }

    static func yesterdayLine(score: Int, verdict: ReadinessVerdict) -> String {
        String(format: C.yesterdayLineFormat, score, C.verdictShort[verdict] ?? "")
    }

    private static func names(_ components: [ReadinessComponent]) -> String {
        let names = components.map { $0 == .hrv ? "o HRV" : "o sono" }
        return names.count > 1 ? names.joined(separator: " e ") : names.first ?? "o HRV"
    }
}
