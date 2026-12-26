import Insights
import Metrics

enum WeekPageConstants {
    static let outcome = "outcome"
    static let body = "body"
    static let guides = [
        outcome: "O que saiu do planejado e o que faltou, com os treinos que mais contam. 2 a 4 frases.",
        body: "O que carga, prontidão, sono e HRV médios indicam sobre como o corpo recebeu a semana. 2 a 3 frases. Se só houver carga, fale só dela.",
    ]
    static let distanceFormat = "Km da semana: %@ km feitos."
    static let plannedDistanceFormat = "Km da semana: %@ km feitos de %@ km planejados."
    static let runsFormat = "Corridas da semana: %d."
    static let plannedRunsFormat = "Corridas da semana: %d de %d planejadas."
    static let strengthFormat = "Força na semana: %d de %d sessões."
    static let dayFormat = "%@: %@"
    static let plannedPart = "planejado %@ km"
    static let donePart = "feito %@ km"
    static let scorePart = "nota %d de 100"
    static let offTargetPart = "fora do alvo de ritmo"
    static let missedPart = "não foi feito"
    static let defaultNoun = "corrida"
    static let nextFormat = "Próxima semana: %@ km planejados."
}

enum RacePageConstants {
    static let summary = "summary"
    static let phaseKeys: [RacePhase: String] = [.warmup: "start", .steady: "middle", .finish: "end"]
    static let phaseTitles: [RacePhase: String] = [.warmup: "Largada", .steady: "Meio", .finish: "Final"]
    static let summaryGuide = "Resumo da prova: o resultado contra a meta e o que mais pesou para ele. 3 a 4 frases."
    static let phaseGuideFormat = "%@: o que aconteceu do km %d ao km %d e quanto isso ajudou ou custou. 1 a 2 frases. O ritmo médio do trecho já está no título: não o repita."
    static let singlePhaseGuideFormat = "%@: o que aconteceu no km %d e quanto isso ajudou ou custou. 1 a 2 frases. O ritmo médio do trecho já está no título: não o repita."
    static let raceFormat = "Prova de %@."
    static let resultFormat = "Resultado: %@, ritmo médio de %@."
    static let goalFormat = "Meta: %@, ritmo médio de %@."
    static let eveFormat = "Previsão antes da prova: %@."
    static let personalRecord = "Foi recorde pessoal."
    static let splitFormat = "km %d: %@"
    static let plannedFormat = "estratégia %@"
    static let climbFormat = "%d m de subida"
    static let heartRateFormat = "FC média %d bpm"
    static let phaseFormat = "%@, km %d a %d: ritmo médio %@."
    static let singlePhaseFormat = "%@, km %d: ritmo médio %@."
    static let gainFormat = "%@: %@ de folga ganhos contra a meta neste trecho."
    static let lossFormat = "%@: %@ perdidos contra a meta neste trecho."
    static let evenFormat = "%@: no ritmo da meta."
    static let phaseClimbFormat = "%@: %d m de subida."
    static let fasterFormat = "Você correu este trecho %d s/km mais rápido que a meta e ganhou %@."
    static let slowerFormat = "Você correu este trecho %d s/km mais devagar que a meta e perdeu %@."
    static let onGoalDraft = "Você manteve o ritmo da meta neste trecho."
    static let slowestFormat = "O km %d foi o mais lento, a %@."
    static let extremesFormat = "O km %d foi o mais rápido, a %@."
    static let separator = ", "
    static let minimumClimb = 10.0
    static let sameSeconds = 1.0
}

enum EvePageConstants {
    static let fastStart = "Segure a largada."
    static let startFormat = "Faça os %d primeiros km a %@, como na estratégia."
    static let singleStartFormat = "Faça o 1º km a %@, como na estratégia."
    static let climbTitleFormat = "A subida vem no km %d."
    static let climbFormat = "Nesse km a inclinação média é de %@%%. Deixe o ritmo ir a %@ e mantenha o esforço."
    static let finishTitle = "Guarde força para o final."
    static let finishFormat = "Nos últimos %d km, a estratégia pede %@."
    static let singleFinishFormat = "No último km, a estratégia pede %@."
    static let lighterTitle = "A semana foi mais leve."
    static let heavierTitle = "A semana não foi mais leve."
    static let readyTitle = "A previsão está dentro da meta."
    static let arrivalTitle = "É assim que você chega."
    static let farTitle = "A meta está à frente da previsão."
    static let weekFormat = "Nesta semana foram %@ km, contra %@ km na maior."
    static let predictionGoalFormat = "A previsão é %@, e a meta é %@."
    static let predictionFormat = "A previsão é %@."
    static let raceFormat = "Prova de %@."
    static let goalFormat = "Meta: %@, ritmo médio de %@."
    static let segmentFormat = "Estratégia do app, %@, km %d a %d: ritmo médio %@."
    static let paceFormat = "Estratégia do app, km %d: %@"
    static let gradeFormat = "subida, inclinação média de %@%%"
    static let hardestFormat = "Maior subida do percurso: km %d."
    static let weeksFormat = "Km das últimas semanas, em ordem: %@."
    static let thisWeekFormat = "Km corridos nesta semana, antes da prova: %@."
    static let biggestFormat = "Maior semana do ciclo: %@ km."
    static let phases: [RacePhase: String] = [.warmup: "largada", .steady: "meio", .finish: "final"]
    static let minimumGrade = 2.0
    static let title = "Para amanhã"
    static let titleToday = "Para hoje"
    static let minutesPerHour = 60
}

enum CyclePageConstants {
    static let progress = "progress"
    static let execution = "execution"
    static let guides = [
        progress: "O que mudou na forma do começo ao fim do ciclo: previsões, prova e prontidão média. 2 a 4 frases.",
        execution: "Como foi a execução: volume, semanas abaixo do previsto, longões e treinos-chave. 2 a 4 frases.",
    ]
    static let weeksFormat = "Ciclo de %d semanas."
    static let volumeFormat = "Volume: %@, %@."
    static let peakFormat = "Maior semana: %@ km."
    static let weekFormat = "Semana %d: %@ km de %@ km"
    static let countFormat = "%@: %@."
    static let longestFormat = "Maior longão: %@ km."
    static let predictionFormat = "%@: de %@ para %@."
    static let readinessFormat = "Prontidão média: de %d no início para %d no fim."
    static let lowReadinessFormat = "Dias com prontidão baixa: %d."
    static let raceFormat = "Prova: %@."
    static let goalFormat = "Meta: %@."
    static let nextPeakTitle = "Maior semana"
    static let nextStartTitle = "Primeira semana"
    static let nextCaption = "definido pelas regras do plano"
    static let changeFormat = "%@ → %@ km"
    static let sameFormat = "%@ km"
}

enum EvolutionPageConstants {
    static let title = "O que explica"
    static let weekFormat = "Semana de %@ a %@"
    static let previousWeeks = 8
    static let trendWeeks = 4
    static let minimumVolumeWeeks = 3
    static let volumeShare = 0.05
    static let wideColumns = 3
    static let periodFormat = "Comparado com o que era %@."
    static let indicatorFormat = "%@: de %@ para %@ (%@)."
    static let currentFormat = "%@: %@ no momento."
    static let trends: [IndicatorTrend: String] = [.better: "melhorou", .worse: "piorou", .same: "estável", .unknown: "sem comparação"]
    static let volumeFormat = "Km de cada semana fechada, da mais antiga para a mais nova: %@."
    static let volumeAveragesFormat = "Média de km por semana: %@ nas primeiras %d semanas e %@ nas últimas %d."
    static let strengthFormat = "Sessões de força em cada semana fechada, da mais antiga para a mais nova: %@."
    static let strengthAverageFormat = "Média de força: %@ sessões por semana."
    static let zonesFormat = "Tempo em Z1 e Z2: %d%%."
    static let zonesChangeFormat = "Tempo em Z1 e Z2: de %d%% para %d%%."
    static let betterTitles: [IndicatorKind: String] = [
        .racePrediction: "Sua previsão de prova melhorou.", .vo2max: "Seu VO2 máx subiu.", .fitness: "Seu fitness subiu.",
        .zone2Pace: "Você corre mais rápido com o mesmo esforço.", .thresholdPace: "Seu ritmo de limiar melhorou.", .monthlyVolume: "Você está correndo mais.",
    ]
    static let worseTitles: [IndicatorKind: String] = [
        .racePrediction: "Sua previsão de prova piorou.", .vo2max: "Seu VO2 máx caiu.", .fitness: "Seu fitness caiu.",
        .zone2Pace: "O ritmo leve ficou mais lento.", .thresholdPace: "Seu ritmo de limiar piorou.", .monthlyVolume: "Você está correndo menos.",
    ]
    static let changeDetailFormat = "%@: de %@ para %@."
    static let volumeUp = "O volume subiu."
    static let volumeDown = "O volume caiu."
    static let volumeSame = "O volume está estável."
    static let volumeDetailFormat = "De %@ para %@ km por semana, em média."
    static let strengthTitle = "A força entra na conta."
    static let strengthDetailFormat = "Você fez %@ sessões por semana, em média."
    static let zonesTitle = "A maior parte do tempo é leve."
    static let zonesHardTitle = "Boa parte do tempo é forte."
    static let zonesDetailFormat = "%d%% do tempo de corrida ficou em Z1 e Z2."
    static let easyShare = 50.0
    static let daysPerWeek = 7
    static let paceUnitKinds: Set<IndicatorKind> = [.zone2Pace, .thresholdPace]
    static let priority: [IndicatorKind] = [.zone2Pace, .thresholdPace, .racePrediction, .vo2max, .fitness, .monthlyVolume]
}
