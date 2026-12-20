import OSLog
import GarminAPI
import Foundation
import Metrics

enum TodayConstants {
    static let appleBaselineTitle = "Primeiras semanas"
    static let appleBaselineText = "O HRV entra na prontidão depois de 14 noites com o Apple Watch. Até lá, a nota usa sono, FC de repouso e carga."
    static let logger = Logger(subsystem: "loop", category: "Today")
    static let moderateThreshold = 40
    static let hardThreshold = 70
    static let fitnessHistoryDays = 60
    static let predictionHistoryDays = 120
    static let endAnchor = "hoje-fim"
    static let comparisonWindowDays = 90.0
    static let comparisonFetchLimit = 120
    static let factorBarFullScale = 10.0
    static let chartHeight: Double = 90
    static let predictionChartHeight: Double = 120
    static let months = [
        "janeiro", "fevereiro", "março", "abril", "maio", "junho",
        "julho", "agosto", "setembro", "outubro", "novembro", "dezembro",
    ]
    static let earlyMonthLimit = 10
    static let midMonthLimit = 20
    static let daysPerWeek = 7.0
    static let predictionLabels = ["5 km", "10 km", "21,1 km", "42,2 km"]
    static let minusSign = "\u{2212}"
    static let ratioFormat = "%.2f"

    static let todayTitle = "Hoje"
    static let syncSeparator = " · "
    static let syncing = "sincronizando"
    static let syncingFormat = "sincronizando %d%%"
    static let syncFailed = "não sincronizou"
    static let syncRefreshing = "atualizando"
    static let syncUpdatedNow = "atualizado agora"
    static let syncUpdatedAtFormat = "atualizado às %@"
    static let syncUpdatedNowSeconds: TimeInterval = 60
    static let workoutZoomID = "hoje-treino"
    static let storeErrorTitle = "Não abriu o banco local"
    static let storeErrorFormat = "O app está usando memória: %@"
    static let readinessTitle = "Prontidão"
    static let readinessEmpty = "Sem dados de recuperação de hoje."
    static let readinessFromYesterday = "De ontem · a de hoje sai quando você acordar"
    static let readinessMissingNight = "Sem dados desta noite"
    static let readinessMissingNightNote = "O relógio não registrou HRV nem sono. Treine pela sensação de hoje."
    static let readinessYesterdayReferenceFormat = "Nota de ontem: %d, só como referência"
    static let watchMissingNight = "Noite sem dados"
    static let watchWaiting = "Aguardando"
    static let readinessWaitingTitle = "Esperando a noite"
    static let readinessWaitingNote = "A nota sai quando o sono e o HRV chegarem do Garmin."
    static let factorPending = "aguardando"
    static let factorNotRecorded = "não registrado"
    static let factorPendingDetail = "Ainda não chegou do Garmin. Até ele chegar, a nota é uma prévia."
    static let openGarminConnect = "Abrir o Garmin Connect"
    static let garminConnectURL = URL(string: "gcm-ciq://")
    static let yesterdayLineFormat = "Ontem: %d, %@"
    static let garminWaitingFormat = "Garmin: %d · conta o sono que falta como zero"
    static let previewWeightPercent: [ReadinessComponent: Int] = [.hrv: 35, .sleep: 25]
    static let bodyBatteryWeightPercent = 20
    static let verdictShort: [ReadinessVerdict: String] = [.hard: "forte", .moderate: "moderado", .rest: "descanso"]
    static let garminReadinessNote = "Nota da Garmin. Sem o sono e o HRV desta noite, o app não calculou a própria."
    static let verdictPhrases: [ReadinessVerdict: String] = [
        .hard: "Pode treinar forte",
        .moderate: "Treino moderado",
        .rest: "Dia de descanso",
    ]
    static let rulerRest = "descanso"
    static let rulerModerate = "moderado"
    static let rulerHard = "forte"

    static let fitnessNow = "hoje"
    static let fitnessPeak = "pico"
    static let fitnessEmpty = "Ainda sem treinos com carga para calcular o fitness."

    static let predictionTitle = "Previsão"
    static let predictionToday = "Hoje"
    static let predictionRaceDay = "No dia da prova"
    static let predictionEmpty = "Ainda sem esforços suficientes para prever."
    static let predictionBandPrefix = "faixa"
    static let predictionYearAgoPrefix = "há 12 meses"
    static let goalPrefix = "meta"
    static let goalOn = "Meta de %@ deve chegar em %@ de %@%@."
    static let goalAfterRace = ", %d %@ depois da prova"
    static let goalBeaten = "A previsão já está abaixo da meta."
    static let goalUnreachable = "Na tendência atual, a meta não é alcançada."

    static let predictionsTitle = "Previsões"
    static let lastRunTitle = "Último treino"
    static let strengthTodayTitle = "Força de hoje"
    static let outlookInDaysFormat = "em %d dias"
    static let outlookInOneDay = "amanhã"
    static let outlookSameDistanceMeters = 300.0
    static let racesDeepLink = "loop://provas"
    static let lastRunNoComparison = "Sem treinos parecidos para comparar."
    static let lastRunDistance = "distância"
    static let lastRunPace = "pace"
    static let lastRunHeartRate = "FC média"
    static let fitnessLegendFitness = "fitness"
    static let fitnessLegendForm = "forma"
    static let fitnessLegendProjection = "tracejado: projeção"
    static let fitnessLegendRace = "prova"
    static let legendSwatchWidth: Double = 14
    static let legendSwatchHeight: Double = 3

    static let detailTitle = "Prontidão"
    static let detailMissingValue = "O relógio não mandou o dado hoje. O peso dele foi para os outros fatores."
    static let detailExplanationTitle = "Como é calculada"
    static let detailExplanationSummary = "Média ponderada de HRV (35%), sono (25%), Body Battery (20%) e carga (20%), comparados com o seu normal dos últimos 30 dias."
    static let detailExplanationExpand = "Ver a conta completa"
    static let detailExplanationCollapse = "Ocultar a conta"
    static let detailExpandSymbol = "chevron.down"
    static let detailExpandRotation: Double = 180
    static let detailScoreTitle = "Nota de hoje"
    static let detailHRVLabel = "HRV (ms)"
    static let detailSleepLabel = "sono"
    static let detailFactorsTitle = "Fatores de hoje"
    static let detailRecoveryTitle = "Recuperação"
    static let detailNormalLabel = "seu normal (30 dias)"
    static let detailWeekLabel = "média 7 dias"
    static let factorNoData = "sem dado"
    static let factorNoNormal = "sem normal"
    static let factorNoNormalDetail = "ainda sem normal de 30 dias"
    static let factorOrder: [ReadinessComponent] = [.hrv, .sleep, .load, .bodyBattery]
    static let detailExplanation = "A prontidão é a média ponderada de quatro notas de 0 a 100: HRV (35%), sono (25%), Body Battery (20%) e carga aguda:crônica (20%). Cada fator mostra quanto empurra a nota de hoje em relação ao seu normal dos últimos 30 dias: peso × (nota do fator hoje − média de 30 dias da nota do fator). O veredito vem dos limites fixos de 40 e 70. O normal só vale a partir de 14 dias com dado nos últimos 30."
    static let loadIdealRange = "ideal 0,8–1,3"

    static let componentNames: [ReadinessComponent: String] = [
        .hrv: "HRV da noite",
        .sleep: "Sono",
        .bodyBattery: "Body Battery ao acordar",
        .load: "Carga da semana",
    ]

    static let sidebarRaceTitle = "Prova-alvo"

    static let rowSpacing: Double = 12
    static let twoColumnMinWidth: Double = 600
    static let heroGaugeSize: Double = 150
    static let compactGaugeSize: Double = 112
    static let placeholderScore = "–"
    static let placeholderDash: [CGFloat] = [2, 14]
    static let driverNameWidth: Double = 112
    static let driverValueWidth: Double = 44
    static let driverArrowValueWidth: Double = 58
    static let driverArrowSize: Double = 9
    static let driverUpSymbol = "arrowtriangle.up.fill"
    static let driverDownSymbol = "arrowtriangle.down.fill"
    static let driverBarHeight: Double = 8
    static let driverScaleMinimum = 10.0
    static let driverDown = "puxa para baixo"
    static let driverUp = "puxa para cima"
    static let stressContextFormat = "Stress do dia %d · só contexto, não entra na nota"
    static let compactCountdownFontSize: Double = 60
    static let bulletPaddingRatio = 0.25
    static let bulletToday = "hoje"
    static let bulletRaceDay = "no dia"
    static let bulletGoal = "meta"
    static let bulletAnd = "e"
    static let bulletLabelInset = 32.0
    static let bulletLabelGap = 64.0
    static let bulletRulerHeight: Double = 104
    static let bulletCompactHeight: Double = 24
    static let bulletRulerTrackY = 44.0
    static let bulletAboveY = 12.0
    static let bulletBelowY = 90.0
    static let bulletTickHeight = 16.0
    static let bulletTickLabelY = 62.0
    static let bulletTickGoalGap = 24.0
    static let bulletRulerSpan = 30.0
    static let bulletMaximumTicks = 4
    static let bulletTickSteps: [Double] = [5, 10, 15, 30, 60, 120, 180, 300, 600, 900, 1_800]
    static let bulletGoalReached = "na meta no dia"
    static let bulletGapBehind = "faltam %@ no dia"
    static let bulletGapAhead = "%@ abaixo da meta no dia"
    static let calendarDash: [CGFloat] = [4, 3]
    static let zoneStripHeight: Double = 4
    static let volumeChartHeight: Double = 190
    static let volumeThisWeek = "esta semana"
    static let volumeClosesFormat = "esta semana · fecha em ~%@"
    static let volumeAverageCaption = "média 4 semanas"
    static let volumeAdherenceCaption = "aderência nas semanas fechadas"
    static let volumeKmFormat = "%@ km"
    static let volumeLegendDone = "realizado"
    static let volumeLegendPlanned = "planejado"
    static let volumeLegendBelow = "abaixo do plano"
    static let volumePercentGood = 0.8
    static let volumeGapOpacity = 0.28
    static let volumeLineWidth = 2.5
    static let volumeHeadroom = 1.15
    static let volumePointSize: Double = 45
    static let volumePlannedPointSize: Double = 14
    static let volumeProjectionOpacity = 0.45
    static let volumeAxisLabelSpacing: Double = 2
    static let volumeAccessibilityFormat = "%@: %@ km realizados, %@ km planejados, %d%%"
    static let volumeAverageLabel = "média 4 sem."
    static let volumeGoalLabel = "meta"
    static let adherenceGood = 0.95
    static let adherenceFormat = "%d%%"
    static let volumeWeekFormat = "d MMM"
    static let blockLabelTopInset: Double = 20
    static let blockLabelBottomInset: Double = 4
    static let blockNow = "Como estou"
    static let blockToday = "O que faço hoje"
    static let blockWeek = "Como vai a semana"
    static let blockOutlook = "Onde vou chegar"
    static let outlookPredictionLabels = ["5 km", "10 km", "21,1 km", "42,2 km"]
    static let outlookRaceFormat = "Prova-alvo · %@"
    static let outlookGoalTodayFormat = "hoje %@"
    static let outlookLongRunsFormat = "%d de %d longões"
    static let outlookFitnessTitle = "Forma até a prova"
    static let outlookFitnessFormat = "%@ no dia"
    static let outlookDividerPadding: Double = 2
    static let planTitle = "Treino de hoje"
    static let workoutSourceGarmin = "Garmin"
    static let workoutSourceTrainer = "seu treinador"
    static let workoutTitleFormat = "%@ · %@"
    static let workoutTomorrowPrefix = "Amanhã"
    static let workoutTomorrowFormat = "Amanhã: %@"
    static let planStepsSeparator = " + "
    static let planRepeatStepFormat = "%d× %@"
    static let workoutNothingTomorrow = "Nada planejado para amanhã."
    static let runDoneTitle = "Corrida de hoje feita"
    static let planEstimateFormat = "%@ km · ~%@"
    static let planStepNames: [PlannedStepKind: String] = [
        .warmup: "Aquecimento", .active: "Bloco", .recovery: "Recuperação", .cooldown: "Desaquecimento", .rest: "Descanso", .other: "Passo",
    ]
    static let planRepeatFormat = "%d×"
    static let stridesTitleFormat = "Strides %d × %@"
    static let stridesWalkBack = "volta andando até o início"
    static let stridesNote = "Os strides preparam o corpo para o primeiro tiro. Corra solto, sem forçar, e volte andando até o início."
    static let planZoneFormat = "Z%d"
    static let planHeartRateFormat = "%d–%d bpm"
    static let planMinutesFormat = "%d min"
    static let planMetersFormat = "%d m"
    static let planKilometersFormat = "%@ km"
    static let planContinuousFormat = "%@ contínuo"
    static let planTitleDatePattern = #"\s+(seg|ter|qua|qui|sex|s[aá]b|dom)\.?\s+\d{1,2}/\d{1,2}(/\d{2,4})?$"#
    static let planShapeHeight: Double = 40
    static let planShapeDefaultPace = 330.0
    static let restLevel = 1
    static let planDetailSeparator = " · "
    static let workoutContextReadiness = "Prontidão"
    static let planShapeLevels: [PlannedStepKind: Int] = [.warmup: 2, .active: 4, .recovery: 1, .cooldown: 1, .rest: 1, .other: 2]
}
