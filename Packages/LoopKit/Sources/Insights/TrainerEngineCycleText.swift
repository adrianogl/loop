import Foundation
import LoopCore

private typealias C = TrainerEngineConstants

extension TrainerEngineText {
    static func focusName(_ focus: TrainerFocus) -> String {
        switch focus {
        case .performance: "Performance"
        case .volume: "Volume"
        case .endurance: "Resistência"
        case .speed: "Velocidade"
        case .maintenance: "Manutenção"
        case .comeback: "Retomada"
        }
    }

    static func weekLabel(_ week: TrainerWeek) -> String {
        week.number.map { "Semana \($0)" } ?? (week.easyOnly ? "Semana de rodagem" : "Dias de entrada")
    }

    static func easyWeekAdded(cycleStart: Day) -> String { "Uma semana só de rodagem entrou antes. O ciclo começa em \(date(cycleStart))." }

    static func renewalChoiceUndone(cycleStart: Day) -> String { "Escolha desfeita. O ciclo começa em \(date(cycleStart))." }

    static func qualityArticle(_ variant: TrainerVariant?) -> String {
        switch variant {
        case .hills: "as"
        case .shortReps: "os"
        default: "o"
        }
    }

    static func shortRepsRule(_ blocks: [TrainerQualityBlock], rest: Double) -> String {
        "Tiros curtos em pace R (Daniels): \(sessionLabel(blocks)), com \(restClock(rest)) andando ou trotando leve entre eles, para repetir com a mesma técnica."
    }

    static func referencePaceRule(_ session: TrainerQualitySession, week: TrainerWeek, restSeconds: Double) -> String {
        let reference = week.cycle?.referenceMeters.map(referenceName) ?? "prova"
        let rests = session.blocks.contains { $0.repeats > 1 }
        return "\(sessionLabel(session.blocks)) no ritmo de \(reference) que o seu limiar indica\(rests ? ", descanso de \(restClock(restSeconds)) parado" : ", sem parar")."
    }

    static func repetitionBasis(_ band: (low: Double, high: Double)) -> String {
        "Pace de \(pace(band.low)) a \(pace(band.high))/km, 15 s/km mais rápido que o VO2 (6 s a cada 400 m)."
    }

    static func cycleSessionTitle(kind: TrainerDayKind, session: TrainerQualitySession, week: TrainerWeek) -> String {
        guard session.variant == .referencePace, let meters = week.cycle?.referenceMeters else { return structureTitle(kind: kind, session: session) }
        return "Ritmo de \(referenceName(meters)) \(sessionLabel(session.blocks))"
    }

    static func referenceName(_ meters: Double) -> String {
        switch meters {
        case 21_000..<21_200: "meia"
        case C.marathonMeters: "maratona"
        default: kilometers(meters)
        }
    }

    static func cycleSessionReason(_ session: TrainerQualitySession, week: TrainerWeek, cycle: TrainerWeekCycle) -> String? {
        if session.variant == .hills { return cycleHillsReason }
        if cycle.focus == .speed, session.variant == .shortReps { return "Os tiros curtos revezam com o limiar, uma semana cada." }
        if session.variant == .shortReps { return "Na base ainda não entra VO2." }
        switch (cycle.focus, week.phase) {
        case (.maintenance, _): return "Um treino forte por semana, alternando limiar e VO2, segura a forma."
        case (.comeback, _): return "O limiar volta curto na segunda metade da retomada."
        case (.speed, _): return session.kind == .vo2max ? "O VO2 é o treino principal deste foco." : "O limiar entra em semanas alternadas para sustentar a velocidade."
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
        } else if focus == .maintenance || focus == .speed {
            "Longão estável para segurar a resistência."
        } else if longest && focus.map(C.cycleLongestFoci.contains) == true {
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
        if step.settings.focus == .maintenance || step.settings.focus == .speed { return "\(done) O volume fica em \(peak)." }
        if step.holdsPeak { return "\(done) O pico fica em \(peak) porque a ênfase passa para o VO2, e volume e intensidade não sobem juntos." }
        if step.wishedPeakMeters != nil { return "\(done) O pico fica em \(peak), o máximo que cabe na sua semana." }
        if step.isAboveRoom { return "\(done) O pico fica em \(peak) porque já passa do que cabe na sua semana." }
        if review.verdict == .increase { return "\(done) O pico fica em \(peak), o limite que você definiu." }
        return "\(done) O pico fica em \(peak)\(keepCause(review))."
    }

    static func emphasisName(_ emphasis: TrainerEmphasis) -> String {
        switch emphasis {
        case .long: "longão e regularidade"
        case .threshold: "limiar"
        case .vo2: "VO2"
        }
    }

    static func emphasisContext(_ kind: TrainerDayKind, session: TrainerQualitySession, week: TrainerWeek) -> String? {
        guard let cycle = week.cycle, cycle.focus == .performance, !week.isRecovery else { return nil }
        switch (cycle.emphasis, kind, week.phase) {
        case (.threshold?, .threshold, .base), (.threshold?, .threshold, .build):
            return "O limiar é a ênfase deste ciclo: os blocos ficam maiores, com os mesmos km ou menos."
        case (.vo2?, .vo2max, .build): return "O VO2 é a ênfase deste ciclo: os tiros maiores chegam mais cedo, e o limiar da semana encurta."
        case (.vo2?, .threshold, .build): return "A ênfase deste ciclo é o VO2, então o limiar fica um pouco menor nesta fase."
        default: return nil
        }
    }

    private static func keepCause(_ review: TrainerCycleReview) -> String {
        if review.reasons.contains(where: { if case .tooShort = $0 { true } else { false } }) { return " porque o ciclo teve poucas semanas" }
        if review.missedRuns != nil { return " porque faltaram corridas" }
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
