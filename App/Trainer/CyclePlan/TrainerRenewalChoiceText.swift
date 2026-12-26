import Insights

enum TrainerRenewalChoiceText {
    private typealias P = TrainerCyclePlanText

    static let runsDone = "Corridas feitas"
    static let startNow = "Começar agora"
    static let easyWeek = "Fazer a semana"
    static let undo = "Desfazer"
    static let easyWeekName = "Semana de rodagem"

    static func runs(_ missed: TrainerMissedRuns) -> String { "\(missed.done) de \(missed.total)" }

    static func needed(_ missed: TrainerMissedRuns) -> String {
        "Para subir, faça pelo menos \(missed.needed) das \(missed.total) corridas do ciclo."
    }

    private static func count(_ runs: Int) -> String { TrainerRenewalChoiceConstants.runWords[runs] ?? "\(runs)" }

    static func change(_ fewer: TrainerFewerRuns) -> String { "Mudar para \(count(fewer.runs)) corridas" }

    static func leaving(_ weekday: Int) -> String { "a rodagem de \(TrainerConstants.weekdayFull[weekday - 1])" }

    static func preview(_ fewer: TrainerFewerRuns, startMeters: Double, peakMeters: Double) -> String {
        let day = "Com \(count(fewer.runs)) corridas, sai \(leaving(fewer.weekday))."
        guard fewer.peakMeters < peakMeters else { return "\(day) O pico continua em \(P.kilometers(peakMeters))." }
        guard fewer.startMeters < fewer.peakMeters else {
            let before = startMeters < peakMeters ? "\(TrainerText.kilometersNumber(startMeters)) a \(P.kilometers(peakMeters))" : P.kilometers(peakMeters)
            return "\(day) O volume fica em \(P.kilometers(fewer.peakMeters)) por semana, no lugar de \(before): é o que cabe em \(count(fewer.runs)) corridas."
        }
        return "\(day) O pico passa de \(P.kilometers(peakMeters)) para \(P.kilometers(fewer.peakMeters)), o que cabe em \(count(fewer.runs)) corridas."
    }

    static func fewerRunsHeadline(_ plan: TrainerPlan) -> String {
        "com \(count(runs(in: plan))) corridas, o pico fica em \(P.kilometers(plan.peakMeters ?? 0))"
    }

    private static func runs(in plan: TrainerPlan) -> Int { plan.structure.values.filter { $0 != .off }.count }

    static func offer(_ offer: TrainerEasyWeekOffer) -> String {
        "Se quiser, faça antes uma semana só de rodagem, com \(P.kilometers(offer.meters)). Com ela, o ciclo começa em \(P.date(offer.cycleStart))."
    }

    static func chosen(_ choice: TrainerRenewalChoice, plan: TrainerPlan) -> String {
        let start = plan.firstDay.map(P.date) ?? ""
        switch choice.option {
        case .startNow: return "O ciclo começa em \(start), sem a semana de rodagem."
        case .easyWeek: return "A semana só de rodagem vem antes. O ciclo começa em \(start)."
        case .keepPeak: return "Você manteve o pico em \(P.kilometers(plan.peakMeters ?? choice.peakMeters))."
        case .fewerRuns:
            let left = choice.weekday.map { ", sem \(leaving($0))" } ?? ""
            return "O ciclo tem \(count(runs(in: plan))) corridas por semana\(left)."
        }
    }
}
