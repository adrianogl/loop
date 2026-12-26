import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

enum TrainerPlanReviewText {
    private typealias C = TrainerCyclePlanText

    static let title = "Revisar plano"
    static let volumeTitle = "Volume por semana"
    static let volumeCaption = "Barras apagadas são as semanas leves."
    static let phasesTitle = "Fases"
    static let expectTitle = "O que esperar"
    static let firstWeekTitle = "Primeira semana"
    static let pacesTitle = "Ritmos"
    static let pacesCaption = "Saem das suas corridas recentes e são atualizados durante o plano."
    static let reviewsTitle = "Análises"
    static let fullReview = "Completa"
    static let partialReview = "Parcial"
    static let partialDetail = "Como está o ciclo e se vale ajustar"
    static let partialMark = "parcial"
    static let weeklyReview = "Fechamento da semana"
    static let weeklyReviewValue = "toda semana"
    static let testHint = "Na última semana, você pode trocar o VO2 por um teste de 3 km ou uma prova. É opcional e deixa a análise mais precisa."
    static let endTitle = "Ao terminar"
    static let nextTitle = "Próximos ciclos"
    static let nextCaption = "Só o ciclo 1 está definido. Os outros são previsão, no melhor caso. Volume, datas e ênfase mudam com cada análise."
    static let changesTitle = "O que pode mudar no caminho"
    static let changesText = "Estes números são a previsão de hoje. No fim de cada semana, o treinador ajusta a próxima pelo que você fez e pelos sinais do corpo. Uma semana leve pode vir antes."
    static let activeTitle = "Você já tem um plano ativo"
    static let newPlanStarts = "Plano novo começa"
    static let planStarts = "Plano começa"
    static let currentPlan = "Plano atual"
    static let afterwards = "Depois disso"
    static let toPrevious = "vai para Ciclos anteriores"
    static let runsAndStrength = "Corridas e força"
    static let staySame = "ficam como estão"
    static let stopsToday = "para hoje"
    static let until = "Até lá"
    static let nothingUntil = "sem treinos do plano"
    static let create = "Criar plano"
    static let replaceToday = "Substituir hoje"
    static let keepCurrent = "Manter o plano atual"
    static let goBack = "Voltar e mudar"
    static let easyOnly = "Só rodagem leve"
    static let lightWeek = "semana leve"
    static let completeReview = "análise completa"
    static let total = "no ciclo inteiro"
    static let largestWeek = "na maior semana"
    static let largestLong = "no maior longão"
    static let qualityCount = "treinos fortes"

    static func replace(on start: Day) -> String { "Substituir em \(C.date(start))" }

    static func runs(until start: Day) -> String { "segue até \(C.date(start.adding(days: -1)))" }

    static func startLabel(_ start: Day, today: Day) -> String { start == today ? "hoje, \(C.date(start))" : C.weekdayDate(start) }

    static func subtitle(_ plan: TrainerPlan) -> String {
        guard let first = plan.firstDay, let last = plan.lastDay else { return "" }
        let runs = plan.structure.values.filter { $0 != .off && $0 != .race }.count
        var parts = [C.range(first, last), "\(runs) corridas por semana"]
        if plan.cycle?.focus == .performance, let meters = plan.cycle?.referenceMeters {
            parts.append("foco em \(C.referenceName(meters).lowercased())")
        }
        return parts.joined(separator: C.separator)
    }

    static func title(_ plan: TrainerPlan) -> String {
        if let cycle = plan.cycle { return C.title(focus: cycle.focus, weeks: cycle.weeks) }
        return "\(plan.target.name) em \(plan.weekCount) semanas"
    }

    static func long(_ meters: Double) -> String { "Longão \(C.kilometers(meters))" }

    static func strongLong(_ long: TrainerStrongLong) -> String {
        switch long.finish {
        case .progressive: "\(C.kilometers(long.meters)) progressivos no fim"
        case .fastFinish: "final forte de \(C.kilometers(long.meters))"
        case .marathonBlocks: "\(long.repeats) × \(C.kilometers(long.meters)) em ritmo de maratona"
        }
    }

    static func emphasisTitle(_ emphasis: TrainerEmphasis) -> String { "Ênfase: \(TrainerEmphasisText.name(emphasis).lowercasedUnlessVO2)" }

    static func emphasisText(_ emphasis: TrainerEmphasis, runs: Int) -> String {
        switch emphasis {
        case .long: "Em Performance, cada ciclo dá mais atenção a um treino. Este firma \(runs == 1 ? "a corrida da semana" : "as \(runs) corridas") e o longão. Limiar e tiros continuam toda semana."
        case .threshold: "Em Performance, cada ciclo dá mais atenção a um treino. Neste, os blocos de limiar crescem antes, com os mesmos km ou menos. Longão e tiros continuam toda semana."
        case .vo2: "Em Performance, cada ciclo dá mais atenção a um treino. Neste, os tiros maiores de VO2 chegam antes, e o limiar encurta para compensar. O pico de km se mantém."
        }
    }

    static func weekRange(_ first: Int, _ last: Int) -> String { first == last ? "S\(first)" : "S\(first) a S\(last)" }

    static func axis(week: Int, meters: Double) -> String { "S\(week)\(C.separator)\(C.wholeKilometers(meters))" }

    static func reviewDay(week: Int, day: Day) -> String { "S\(week)\(C.separator)\(C.date(day))" }

    static func ending(_ cycle: TrainerCycleSettings, after last: Day) -> String {
        guard cycle.continuous else { return "O plano termina, e você cria o próximo." }
        let next = cycle.focus == .comeback
            ? "O próximo ciclo começa em Performance"
            : "Um novo ciclo de \(C.info(cycle.focus).name) começa em \(C.date(last.adding(days: 1)))"
        return next + ", com o volume ajustado pela análise\(cycle.focus == .performance ? " e ênfase no que menos evoluiu" : "")."
    }

    static func activePlan(_ plan: TrainerPlan, week: Int?) -> String {
        [planName(plan), TrainerText.weekProgress(index: week, total: plan.weekCount)].compactMap { $0 }.joined(separator: C.separator)
    }

    static func planName(_ plan: TrainerPlan) -> String { plan.cycle.map { C.info($0.focus).name } ?? plan.target.name }

    static func pace(_ workouts: [TrainerWorkout]) -> String? {
        guard let first = workouts.first else { return nil }
        return TrainerText.paceRange(low: first.paceLow, high: first.paceHigh)
    }
}
