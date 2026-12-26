import Foundation
import Insights

enum TrainerCyclesText {
    private typealias P = TrainerCyclePlanText

    static let title = "Ciclos"
    static let caption = "Barras cheias são semanas feitas. A verde é a atual, e as apagadas são previsão."
    static let changeProgression = "Mudar progressão"
    static let forecast = "previsão"
    static let samePeak = "mesmo pico"
    static let reviewLink = "Ver análise do ciclo"
    static let startMeters = "Km para começar"
    static let peakMeters = "Km no pico"

    static func detail(_ cycle: TrainerCycleOutlook) -> String {
        let lines = [P.range(cycle.first, cycle.last), P.info(cycle.focus).name + (cycle.focus != .performance && cycle.holdsPeak ? ", \(samePeak)" : "")]
        guard cycle.focus == .performance else { return lines.joined(separator: "\n") }
        let emphasis = cycle.emphasis.map(TrainerEmphasisText.legend)
            ?? (cycle.state == .forecast ? TrainerEmphasisText.byReview : nil)
        guard let emphasis else { return lines.joined(separator: "\n") }
        return (lines + [emphasis + (cycle.holdsPeak ? ", \(samePeak)" : "")]).joined(separator: "\n")
    }

    static func volume(_ cycle: TrainerCycleOutlook) -> String {
        cycle.startMeters == cycle.peakMeters ? P.kilometers(cycle.peakMeters) : P.peaks([cycle.startMeters, cycle.peakMeters])
    }

    static func isCurrent(_ cycle: TrainerCycleOutlook) -> Bool {
        if case .current(let week) = cycle.state { week > 0 } else { false }
    }

    static func state(_ cycle: TrainerCycleOutlook) -> String? {
        switch cycle.state {
        case .done(let record): "\(Int((record.doneShare * 100).rounded()))% feito"
        case .current(let week): week > 0 ? "agora, semana \(week)" : nil
        case .forecast: forecast
        }
    }

    static func chartLabel(_ outlook: [TrainerCycleOutlook]) -> String {
        "Volume por semana nos ciclos, com pico de \(outlook.map { TrainerText.kilometersNumber($0.peakMeters) }.joined(separator: ", ")) km"
    }

    static func peaksLine(_ outlook: [TrainerCycleOutlook]) -> String { "Pico: \(P.peaks(outlook.map(\.peakMeters)))" }

    static func cardTitle(_ plan: TrainerPlan, week: TrainerWeek?) -> String {
        let progress = week.flatMap { TrainerText.weekProgress(index: $0.number, total: plan.weekCount) }
            ?? (week?.easyOnly == true ? TrainerRenewalChoiceText.easyWeekName.lowercased() : nil)
        guard plan.cycle?.continuous == true || plan.cycleNumber > 1 else {
            return TrainerPlanPageText.capitalized(progress ?? "dias de entrada")
        }
        return "\(P.cycleTitle(plan.cycleNumber)) · \(progress ?? "dias de entrada")"
    }

    static func cardSubtitle(_ cycle: TrainerCycleSettings) -> String {
        "\(P.info(cycle.focus).name) · \(cycle.continuous ? "ciclo contínuo" : "\(cycle.weeks) semanas")"
    }

    static func renewalTitle(_ number: Int) -> String { "\(P.cycleTitle(number)) completo" }

    static func renewalHeadline(before: Double, after: Double) -> String {
        let peak = P.kilometers(after)
        if after > before { return "o pico sobe para \(peak)" }
        return after < before ? "o pico baixa para \(peak)" : "o pico continua em \(peak)"
    }

    static func renewalTone(before: Double, after: Double) -> DSStateTone {
        after > before ? .good : after < before ? .attention : .neutral
    }

    static func change(_ before: Double, _ after: Double) -> String {
        before == after ? P.kilometers(after) : P.peaks([before, after])
    }

    static func keep(_ meters: Double) -> String { "Manter \(P.kilometers(meters))" }
}
