import Foundation

private typealias C = TrainerEngineConstants

extension TrainerEngineText {
    static func focusName(_ focus: TrainerFocus) -> String {
        switch focus {
        case .performance: "Performance"
        case .volume: "Volume"
        case .maintenance: "Manutenção"
        case .comeback: "Retomada"
        }
    }

    static func weekLabel(_ week: TrainerWeek) -> String {
        week.number.map { "Semana \($0)" } ?? "Dias de entrada"
    }

    static func qualityArticle(_ variant: TrainerVariant?) -> String {
        switch variant {
        case .hills: "as"
        case .shortReps: "os"
        default: "o"
        }
    }

    static let shortRepsRule = "Tiros curtos em pace R (Daniels), com trote na mesma distância entre eles: velocidade e técnica sem pesar."

    static func referencePaceRule(_ session: TrainerQualitySession, week: TrainerWeek, restSeconds: Double) -> String {
        let reference = week.cycle?.referenceMeters.map(referenceName) ?? "prova"
        return "\(sessionLabel(session.blocks)) no ritmo de \(reference) que o seu limiar indica, descanso de \(restClock(restSeconds)) parado."
    }

    static func repetitionBasis(_ band: (low: Double, high: Double)) -> String {
        "Pace de \(pace(band.low)) a \(pace(band.high))/km, um pouco mais rápido que o VO2."
    }

    static func cycleSessionTitle(kind: TrainerDayKind, session: TrainerQualitySession, week: TrainerWeek) -> String {
        guard session.variant == .referencePace, let meters = week.cycle?.referenceMeters else { return structureTitle(kind: kind, session: session) }
        return "Ritmo de \(referenceName(meters)) \(sessionLabel(session.blocks))"
    }

    static func referenceName(_ meters: Double) -> String {
        switch meters {
        case 21_000..<21_200: "meia"
        default: kilometers(meters)
        }
    }

    static func cycleSessionReason(_ session: TrainerQualitySession, week: TrainerWeek, cycle: TrainerWeekCycle) -> String? {
        if session.variant == .hills { return cycleHillsReason }
        if session.variant == .shortReps { return "Na base ainda não entra VO2." }
        switch (cycle.focus, week.phase) {
        case (.maintenance, _): return "Um treino forte por semana, alternando limiar e VO2, segura a forma."
        case (.comeback, _): return "O limiar volta curto na segunda metade da retomada."
        case (_, .base): return "Na base, o limiar acompanha a subida dos km."
        case (_, .build): return "Na construção, a carga dos treinos fortes sobe junto com o volume."
        case (_, .specific): return cycle.focus == .performance ? "Fase específica: perto do ritmo que você quer melhorar." : nil
        default: return nil
        }
    }

    static func cycleLongReason(week: TrainerWeek, longest: Bool, previousLong: Double?, note: String?) -> String {
        let focus = week.cycle?.focus
        var text = if week.isRecovery {
            "Semana leve: o longão encurta."
        } else if focus == .maintenance {
            "Longão estável para segurar a resistência."
        } else if longest && (focus == .performance || focus == .volume) {
            "O maior longão deste bloco de semanas."
        } else {
            "O longão acompanha o volume da semana."
        }
        if let previousLong, !week.isRecovery { text += " O anterior teve \(kilometers(previousLong))." }
        return note.map { "\(text) \($0)" } ?? text
    }

    static func cycleRenewed(review: TrainerCycleReview, before: Double, step: TrainerCycleStep) -> String {
        let done = "Cumpriu \(Int((review.doneShare * 100).rounded()))% do volume do ciclo."
        let peak = kilometers(step.peakMeters)
        if step.peakMeters > before { return "\(done) O pico sobe de \(kilometers(before)) para \(peak)." }
        if step.peakMeters < before { return "\(done) O pico desce de \(kilometers(before)) para \(peak)\(decreaseCause(review))." }
        if step.settings.focus == .maintenance { return "\(done) O volume fica em \(peak)." }
        if step.holdsPeak { return "\(done) O pico fica em \(peak) para o corpo se firmar antes de subir de novo." }
        if review.verdict == .increase { return "\(done) O pico fica em \(peak), o limite que você definiu." }
        return "\(done) O pico fica em \(peak)\(keepCause(review))."
    }

    private static func keepCause(_ review: TrainerCycleReview) -> String {
        if review.reasons.contains(where: { if case .tooShort = $0 { true } else { false } }) { return " porque o ciclo teve poucas semanas" }
        if review.doneShare < C.cycleIncreaseShare { return " porque faltou volume" }
        if review.reasons.contains(.noProgress) { return " porque a forma não melhorou" }
        if let first = review.readinessFirst, let last = review.readinessLast, first - last > C.cycleReadinessTolerance {
            return " porque a prontidão caiu"
        }
        return " porque faltaram corridas"
    }

    private static func decreaseCause(_ review: TrainerCycleReview) -> String {
        if review.doneShare < C.cycleDecreaseShare { return " porque faltou volume" }
        if review.extraLightWeeks.count >= 2 { return " porque foram \(review.extraLightWeeks.count) semanas leves além das previstas" }
        return " porque a prontidão caiu"
    }
}
