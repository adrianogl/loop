import Insights
import WorkoutAnalysis

enum WorkoutFeedbackConstants {
    static let priority: [FindingKind] = [
        .blockOffTarget, .stepIncomplete, .courseDescentFaster, .zoneAboveTarget, .cardiacDrift, .paceFade, .runFormFade, .hardOnLowReadiness, .highAcuteChronic,
        .windAgainst, .climbSlower, .descentFaster, .lowerHeartRateThanBefore, .goodRecovery, .steadyPace, .blockInTarget,
    ]

    static let slower = ("mais lento que o alvo", "mais lentos que o alvo", "mais lenta que o alvo", "mais lentas que o alvo")
    static let faster = ("mais rápido que o alvo", "mais rápidos que o alvo", "mais rápida que o alvo", "mais rápidas que o alvo")
    static let notExecuted = ("não feito", "não feitos", "não feita", "não feitas")
    static let incomplete = ("incompleto", "incompletos", "incompleta", "incompletas")
    static let heartRateAbove = "com FC acima do alvo"
    static let heartRateBelow = "com FC abaixo do alvo"
    static let articleFeminine = "a"
    static let articleMasculine = "o"
    static let fade = "com queda de ritmo no fim"
    static let recovered = "com a FC caindo rápido"
    static let steady = "com pace constante"
    static let steadyLevel = "com pace constante no plano"
    static let climbTitle = "Ritmo mais lento nas subidas"
    static let descentTitle = "Ritmo mais rápido na descida"
    static let courseDescentTitle = "Descida mais rápida que o alvo ajustado"
    static let windRangeFormat = "Vento contra do km %d ao %d"
    static let windSingleFormat = "Vento contra no km %d"
    static let formTitle = "Forma caindo no fim"
    static let whyClimbGroupFormat = "Subida custa ritmo com o mesmo esforço. No equivalente no plano, esses km ficaram entre %@ e %@/km."
    static let whyDescentGroupFormat = "A descida ajuda o ritmo sem esforço a mais. No equivalente no plano, esses km ficaram entre %@ e %@/km."
    static let workoutNoun = "treino"
    static let target = "alvo"
    static let fromPeakFormat = "−%d a −%d bpm desde o pico"
    static let jogAt = "trote a"
    static let driftFormat = "%d → %d bpm (+%d%%)"

    static let whySlowerGroup = "Ficaram abaixo do estímulo pedido para o treino."
    static let whyHighestRecoveryFormat = "O %@ veio depois da recuperação mais alta do treino (%d bpm)."
    static let whyNextBlockFormat = " O %@, logo depois, ficou abaixo do alvo."

    static let leftOne = "saiu"
    static let leftMany = "saíram"

    static let nextTips: [FindingKind: String] = [
        .zoneAboveTarget: "Aqueça e solte mais devagar, para o bloco leve ficar em zona baixa.",
        .cardiacDrift: "Beba água durante o treino.",
        .paceFade: "Comece os blocos alguns segundos por km mais lento para segurar o ritmo até o fim.",
        .hardOnLowReadiness: "Em dia de prontidão baixa, troque o treino forte por um leve.",
        .highAcuteChronic: "Segure o volume nos próximos dias.",
    ]
    static let gelMinimumMeters = 15_000.0
    static let nextReadiness = "Tente de novo num dia de prontidão melhor."
    static let nextCompleteDistance = "Complete a distância planejada."
    static let nextCompleteBlocks = "Complete todos os blocos planejados."
    static let nextSlower = "Mire o meio da faixa de pace em todos os blocos, desde o primeiro."
    static let nextFaster = "Segure os blocos dentro da faixa, sem passar do limite rápido."
    static let nextHeartRateAbove = "Reduza o ritmo quando a FC passar do alvo."
    static let nextHeartRateBelow = "Suba o ritmo até a FC entrar no alvo."
    static let nextRepeat = "Repita a estrutura: o treino saiu como planejado."

    static let hardZone = 4
    static let mostlyGoodRatio = 4
    static let maximumSentences = 3
    static let hotTemperature = 25.0
    static let deviations: [BlockVerdict] = [.slower, .faster, .heartRateAbove, .heartRateBelow]
    static let fulfilledOrder: [AnalysisSection] = [.good, .series, .fix, .context]
    static let offTargetOrder: [AnalysisSection] = [.fix, .good, .series, .context]
    static let tipKinds: Set<FindingKind> = [.blockOffTarget, .stepIncomplete, .cardiacDrift, .highAcuteChronic]
    static let separator = " · "
    static let bpmUnit = " bpm"
    static let secondsPerKilometer = "s/km"
    static let average = "média"
    static let listJoiners = [", ", " e "]
    static let ofFeminine = "da"
    static let ofMasculine = "do"

    static let headlineFulfilled = "Treino cumprido"
    static let headlineNounFormat = "%@ no ponto"
    static let headlineStoppedFormat = "Você parou no km %@ de %@"
    static let headlineDriftFormat = "A FC subiu %d%% com o ritmo igual"
    static let headlineFreeFormat = "Corrida de %@ km a %@/km"
    static let headlineSkippedOneFormat = "Faltou %d dos %d %@"
    static let headlineSkippedFormat = "Faltaram %d dos %d %@"
    static let headlineIncompleteOneFormat = "%d dos %d %@ ficou incompleto"
    static let headlineIncompleteFormat = "%d dos %d %@ ficaram incompletos"
    static let headlineMostlyGoodFormat = "Bom treino: %d dos %d %@ no alvo"
    static let headlineStartedFast = "Você começou forte demais"
    static let headlineFasterFormat = "%@ rápidos demais"
    static let headlineAllFaster = "Ritmo mais forte que o pedido"
    static let headlineAllSlower = "Ritmo mais lento que o pedido"
    static let headlineSlowLast = "Faltou ritmo no último"
    static let headlineSlowEndFormat = "Faltou ritmo nos %d últimos"
    static let headlineSlowerFormat = "Faltou ritmo em %d dos %d %@"
    static let headlineHeartRateAbove = "FC acima do alvo"
    static let headlineHeartRateBelow = "FC abaixo do alvo"
    static let headlineLosses: [ScoreReason: String] = [
        .lessEfficient: "Ritmo cumprido, com mais esforço",
        .lessEfficientThanRaces: "Ritmo cumprido, com mais esforço",
        .easyTooHard: "Ritmo cumprido, com FC alta",
        .hardTooEasy: "Ritmo cumprido, com FC baixa",
    ]
    static let headlineRaceLosses: [ScoreReason: String] = [
        .slowerThanTarget: "Prova abaixo da meta",
        .offStrategy: "Prova fora da estratégia",
    ]

    static let versusDayFormat = "em %@"
    static let versusLastTime = "da última vez"
    static let seriesFormat = "Os %d %@ saíram %@ de média, %@%@."
    static let singleNounFormat = "%@ %@, %@."
    static let atPaceFormat = "a %@/km"
    static let atHeartRateFormat = "com FC de %d bpm"
    static let insideTarget = "dentro do alvo"
    static let allCompleted = "todos completos"
    static let nearTarget = "bem perto do alvo"
    static let evenPace = "em ritmo parelho"
    static let inZoneFormat = "com a FC em Z%d"
    static let otherFormat = ", e os %d de %@ também foram bem"
    static let otherOneFormat = ", e o de %@ também foi bem"
    static let otherNamedFormat = ", e os %d %@ também foram bem"
    static let otherNamedOneFormat = ", e o %@ também foi bem"
    static let otherSeriesClause = ", e o resto do treino também foi bem"
    static let lowerHeartRateSentenceFormat = "Sua FC ficou %d bpm mais baixa que %@, no mesmo pace."
    static let driftRangeFormat = "A FC foi de %d para %d bpm."
    static let heatCauseFormat = "Fazia %d °C, e o calor costuma causar isso."
    static let heldPaceFormat = "O ritmo ficou firme até o km %d e depois caiu %d s/km"
    static let heldHeartRateFormat = ", e a FC subiu %d bpm"
    static let heartRateRiseFormat = "A FC subiu %d bpm entre os primeiros e os últimos km."
    static let pauseOneFormat = "Você fez uma pausa no km %@."
    static let pauseManyFormat = "Você fez %d pausas, a primeira no km %@."
    static let readinessCauseFormat = "Sua prontidão estava em %d de 100, o que pode explicar."
    static let incompleteFormat = "Você fez %d%% %@ %@, a %@/km."
    static let completedFormat = "Você completou %d dos %d %@, a %@/km."
    static let noneCompletedFormat = "Nenhum dos %d %@ foi completo."
    static let heldUntilFormat = "Você segurou o alvo até o %@ e depois ficou %d s/km mais lento."
    static let firstOnesFormat = "Os %d primeiros %@"
    static let lastOnesFormat = "Os %d últimos %@"
    static let lastFadedClause = " e os últimos perderam ritmo"
    static let stayedOne = "ficou"
    static let stayedMany = "ficaram"
    static let causeSleepFormat = "A noite foi de %dh%02d de sono, o que pode explicar."
    static let causeSleepScoreFormat = "A nota do sono foi %d, o que pode explicar."
    static let causeHrv = "Seu HRV estava abaixo da faixa, o que pode explicar."
    static let causeBatteryFormat = "Você acordou com Body Battery %d, o que pode explicar."

    static let onPace = "no ritmo"
    static let completed = "completos"
    static let onTarget = "no alvo"
    static let seriesTitleFormat = "%d × %@"
    static let passedFormat = "%@ passaram do alvo por até %d s/km."
    static let passedOneFormat = "Só o %@ passou, por %d s/km."
    static let passedSingleFormat = "Passou do alvo por %d s/km."
    static let passedNote = "É pouco e não tira nota."
    static let inZoneTitleFormat = "em Z%d"
    static let drift = "com a FC subindo no fim"
    static let driftTitle = "FC subindo no fim"
    static let lowerHeartRateTitle = "FC mais baixa no mesmo pace"
    static let lowerHeartRatePartFormat = "FC mais baixa no mesmo pace em %d dos %d %@"
    static let lowerHeartRateFormat = "%d bpm a menos que %@"
    static let whyLowerHeartRate = "Você fez o mesmo ritmo com menos esforço."
    static let lowReadinessTitle = "Prontidão baixa no dia"
    static let lowReadinessFormat = "%d de 100"
    static let whyLowReadinessFulfilled = "O treino saiu bem mesmo assim, mas o corpo vai pedir mais descanso."
    static let whyLowReadinessOff = "Pode ter pesado no resultado, e o corpo vai pedir mais descanso."
    static let highLoadTitle = "Você correu bem mais nesta semana que nas últimas quatro"
    static let highLoadFormat = "carga %@ %@ a média das 4 semanas"
    static let timesOne = "vez"
    static let timesMany = "vezes"
    static let timesManyFrom = 2.0
    static let whyHighLoad = "A carga subiu rápido, e o risco de lesão sobe junto."
    static let whyRemainingFormat = "Faltaram %@ para fechar a distância planejada."

    static let nextToday = "Para hoje"
    static let nextTomorrow = "Para amanhã"
    static let nextPlanEasyFormat = "Faça os %@ de rodagem bem leves."
    static let nextPlanFormats: [TrainerDayKind: String] = [
        .easy: nextPlanEasyFormat,
        .optionalEasy: "Se for correr os %@ opcionais, vá bem leve.",
        .long: "Comece os %@ do longão devagar e guarde força para o fim.",
        .threshold: "Nos %@ de %@, comece o primeiro bloco no meio do alvo.",
        .vo2max: "Nos %@ de %@, comece o primeiro tiro no meio do alvo.",
        .race: "Largue no ritmo da meta nos %@ da prova, sem passar dele no começo.",
    ]
    static let reasonToday = "Hoje"
    static let reasonWorkout = "Este treino"
    static let reasonHardLowFormat = "%@ foi forte e sua prontidão estava baixa."
    static let reasonHardFormat = "%@ foi forte."
    static let reasonLow = "Sua prontidão estava baixa."
    static let nextFasterFormat = "Na próxima, faça o primeiro perto de %@."
    static let nextFasterSingleFormat = "Na próxima, fique perto de %@."
    static let nextSlowerFormat = "Na próxima, mire %@/km desde o primeiro."
    static let nextSlowerSingleFormat = "Na próxima, mire %@/km desde o começo."
    static let nextLead = "No próximo, "
    static let nextSlowStartFormat = "comece %d s/km mais devagar"
    static let nextGelFormat = "tome gel antes do km %d"
    static let slowStartStep = 5.0
    static let gelLeadKilometers = 2.0
}
