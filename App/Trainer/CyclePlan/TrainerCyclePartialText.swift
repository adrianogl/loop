import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

enum TrainerCyclePartialText {
    private typealias C = TrainerCyclePartialConstants
    private typealias P = TrainerCyclePlanText

    static let title = "Como está o ciclo"
    static let onTrack = "no caminho"
    static let adjust = "vale ajustar"
    static let changeFocusHeadline = "vale trocar de foco"
    static let apply = "Aplicar"
    static let switchFocus = "Trocar foco"
    static let keepFocus = "Manter"
    static let changeFocus = "Mudar foco"
    static let notice = "Veja também como está o ciclo."
    static let emailAction = "Abra a semana no app para aplicar ou manter."

    static func headline(_ partial: TrainerCyclePartial) -> String {
        switch partial.suggestion ?? partial.choice?.suggestion {
        case .peak?: adjust
        case .focus?: changeFocusHeadline
        case nil: onTrack
        }
    }

    static func tone(_ partial: TrainerCyclePartial) -> DSStateTone {
        partial.suggestion == nil && partial.choice == nil ? .good : .attention
    }

    static func cardLine(_ partial: TrainerCyclePartial) -> String {
        "\nAnálise parcial: \(partial.choice.map(decided) ?? headline(partial))"
    }

    private static func decided(_ choice: TrainerCycleChoice) -> String { choice.accepted ? "ajuste aplicado" : "plano mantido" }

    static func summary(_ partial: TrainerCyclePartial) -> String {
        switch partial.suggestion ?? partial.choice?.suggestion {
        case .focus?: return "Os treinos fortes saíram no alvo, mas a previsão parou de melhorar."
        case .peak?: return adjustReason(partial)
        case nil:
            let done = "\(blockName(partial)) de 4 semanas completo."
            if let change = partial.thresholdHeartRate?.change, change <= -C.stableHeartRate { return "\(done) A FC no limiar está mais baixa." }
            if let change = partial.prediction?.change, change <= -C.stablePrediction { return "\(done) A previsão de \(distance(partial)) melhorou." }
            return partial.volumeShare < C.lowShare ? "\(done) O volume ficou um pouco abaixo do planejado." : "\(done) O volume saiu perto do planejado."
        }
    }

    private static func blockName(_ partial: TrainerCyclePartial) -> String {
        switch partial.number / 4 {
        case 1: "Primeiro bloco"
        case 2: "Segundo bloco"
        default: "Terceiro bloco"
        }
    }

    private static func adjustReason(_ partial: TrainerCyclePartial) -> String {
        let isShort = partial.volumeShare < C.lowShare
        let isTired = (partial.readiness?.change ?? 0) < -C.stableReadiness
        if isShort, isTired { return "O volume ficou abaixo do planejado e a prontidão caiu nas últimas semanas." }
        if isShort { return "O volume ficou bem abaixo do planejado." }
        if isTired { return "A prontidão caiu nas últimas semanas." }
        return "Houve \(partial.extraLightWeeks) semanas leves fora do previsto."
    }

    static func lanes(_ partial: TrainerCyclePartial) -> [TrainerPartialLane] {
        var lanes = [TrainerPartialLane(title: "Volume do bloco", value: percent(partial.volumeShare))]
        if partial.quality.total > 0 {
            lanes.append(TrainerPartialLane(title: partial.hasVo2 ? "Limiar e VO2 no alvo" : "Limiar no alvo", value: count(partial.quality)))
        }
        lanes.append(TrainerPartialLane(title: "Corridas feitas", value: count(partial.runs)))
        if let trend = partial.thresholdHeartRate { lanes.append(heartRate(trend)) }
        if let trend = partial.prediction { lanes.append(prediction(trend, partial: partial)) }
        if let trend = partial.readiness { lanes.append(readiness(trend)) }
        return lanes
    }

    private static func heartRate(_ trend: TrainerCycleTrend) -> TrainerPartialLane {
        let change = trend.change.map { $0.rounded() }
        let note = change.map { abs($0) < C.stableHeartRate ? "\(C.equal)estável" : "\($0 < 0 ? C.down : C.up)\(Int(abs($0))) bpm a \($0 < 0 ? "menos" : "mais")" }
        return TrainerPartialLane(
            title: "FC no limiar", value: whole(trend.now), note: note, tone: change.map { $0 <= -C.stableHeartRate ? .good : .neutral } ?? .neutral
        )
    }

    private static func prediction(_ trend: TrainerCycleTrend, partial: TrainerCyclePartial) -> TrainerPartialLane {
        let change = trend.change.map { $0.rounded() }
        let note = change.map { value in
            abs(value) < C.stablePrediction
                ? partial.number > 4 ? "\(C.equal)igual à S\(partial.number - 4)" : "\(C.equal)igual ao começo"
                : "\(value < 0 ? C.up : C.down)\(seconds(abs(value))) a \(value < 0 ? "menos" : "mais")"
        }
        return TrainerPartialLane(
            title: "Previsão de \(distance(partial))", value: WorkoutFormat.clock(trend.now), note: note,
            tone: change.map { $0 <= -C.stablePrediction ? .good : $0 >= C.stablePrediction ? .attention : .neutral } ?? .neutral
        )
    }

    private static func readiness(_ trend: TrainerCycleTrend) -> TrainerPartialLane {
        let change = trend.change
        let points = change.map { Int(abs($0).rounded()) } ?? 0
        let note = change.map { abs($0) <= C.stableReadiness ? "\(C.equal)estável" : "\($0 < 0 ? C.down : C.up)\(points) pontos a \($0 < 0 ? "menos" : "mais")" }
        return TrainerPartialLane(
            title: "Prontidão média", value: whole(trend.now), note: note,
            tone: change.map { $0 < -C.stableReadiness ? .attention : $0 > C.stableReadiness ? .good : .neutral } ?? .neutral
        )
    }

    static func suggestionLane(_ suggestion: TrainerCycleSuggestion) -> TrainerPartialLane {
        switch suggestion {
        case .peak(let from, let to): TrainerPartialLane(title: "Sugestão: pico", value: P.peaks([from, to]))
        case .focus(let from, let to):
            TrainerPartialLane(title: "Sugestão: foco", value: "\(P.info(from).name)\(P.arrow)\(P.info(to).name)", isPlainText: true)
        }
    }

    static func accept(_ suggestion: TrainerCycleSuggestion) -> String {
        if case .focus = suggestion { switchFocus } else { apply }
    }

    static func keep(_ suggestion: TrainerCycleSuggestion) -> String {
        if case .peak(let from, _) = suggestion { "Manter \(P.kilometers(from))" } else { keepFocus }
    }

    static func footer(_ partial: TrainerCyclePartial) -> String? {
        if let suggestion = partial.suggestion, let week = partial.startWeek {
            if case .focus = suggestion { return "Se trocar, vale a partir da semana \(week)." }
            return "Se aplicar, vale a partir da semana \(week)."
        }
        if let choice = partial.choice { return choiceLine(choice) }
        guard let next = partial.nextReviewWeek else { return nil }
        return partial.isNextReviewComplete
            ? "Nada muda no plano. A análise completa é na semana \(next)." : "Nada muda no plano. A próxima parcial é na semana \(next)."
    }

    private static func choiceLine(_ choice: TrainerCycleChoice) -> String {
        guard choice.accepted, let from = choice.from else {
            switch choice.suggestion {
            case .peak(let from, _): return "Você manteve o pico em \(P.kilometers(from))."
            case .focus(let from, _): return "Você manteve o foco em \(P.info(from).name)."
            }
        }
        switch choice.suggestion {
        case .peak(_, let to): return "Você aplicou o pico de \(P.kilometers(to)), a partir de \(P.date(from))."
        case .focus(_, let to): return "Você trocou o foco para \(P.info(to).name), a partir de \(P.date(from))."
        }
    }

    static func nextStep(_ suggestion: TrainerCycleSuggestion) -> String {
        guard case .focus(_, let to) = suggestion else { return apply }
        return "Próximo passo: \(P.info(to).name)"
    }

    static func nextStepReason(_ suggestion: TrainerCycleSuggestion) -> String {
        guard case .focus(let from, _) = suggestion else { return "" }
        return switch from {
        case .volume: "Você já tem a base. Agora dá para transformar em ritmo."
        case .endurance: "O longão já cresceu. Agora dá para trabalhar o ritmo."
        case .speed: "A velocidade já foi trabalhada. Agora dá para sustentar o ritmo por mais tempo."
        default: "Você segurou a forma. Agora dá para voltar a evoluir."
        }
    }

    static func stay(_ suggestion: TrainerCycleSuggestion) -> String {
        guard case .focus(let from, _) = suggestion else { return keepFocus }
        return "Seguir em \(P.info(from).name)"
    }

    static func renewalStart(_ start: Day?, first: Day) -> String {
        guard let start, start > first else { return "Aceitando antes do primeiro treino, vale desde a semana 1." }
        return "Se mudar agora, vale a partir de \(P.date(start))."
    }

    static func emailText(_ partial: TrainerCyclePartial) -> String {
        let label = headline(partial)
        let numbers = lanes(partial).map { lane in
            let note = lane.note.map { " (\(plain($0)))" } ?? ""
            return "\(lane.title): \(lane.value)\(note)"
        }.joined(separator: "; ")
        var parts = ["\(label.prefix(1).uppercased())\(label.dropFirst()). \(summary(partial))", "\(numbers)."]
        if let suggestion = partial.suggestion {
            let lane = suggestionLane(suggestion)
            parts.append("\(lane.title), \(lane.value). \(emailAction)")
        }
        if let footer = footer(partial) { parts.append(footer) }
        return parts.joined(separator: " ")
    }

    private static func plain(_ note: String) -> String {
        [C.up, C.down, C.equal].reduce(note) { $0.replacingOccurrences(of: $1, with: "") }
    }

    static func sections(_ sections: [WeeklyReviewSection], partial: TrainerCyclePartial?) -> [WeeklyReviewSection] {
        guard let partial else { return sections }
        var result = sections
        let index = max(result.count - 1, 0)
        var text = emailText(partial)
        if result.count >= WeeklyPublishConstants.sectionsLimit {
            text += " \(result[index - 1].title): \(result[index - 1].text)"
            result.remove(at: index - 1)
            result.insert(WeeklyReviewSection(title: title, text: text), at: index - 1)
        } else {
            result.insert(WeeklyReviewSection(title: title, text: text), at: index)
        }
        return result
    }

    private static func distance(_ partial: TrainerCyclePartial) -> String { P.referenceName(partial.predictionMeters).lowercased() }

    private static func percent(_ share: Double) -> String { "\(Int((share * 100).rounded()))%" }

    private static func count(_ count: TrainerCycleCount) -> String { "\(count.done) de \(count.total)" }

    private static func whole(_ value: Double) -> String { String(Int(value.rounded())) }

    private static func seconds(_ value: Double) -> String { value < 60 ? "\(Int(value)) s" : WorkoutFormat.clock(value) }
}
