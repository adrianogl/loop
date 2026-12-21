import Foundation
import Insights
import Metrics
import os
import Storage

enum RacesConstants {
    static let keepRace = "Manter a prova"
    static let deleteConfirmation = DSConfirmContent(title: deleteConfirm, confirmTitle: delete, keepTitle: keepRace, style: .destructive)

    static let logger = Logger(subsystem: "loop", category: "Races")
    static let title = "Provas e metas"
    static let priorityFormat = "prova %@"
    static let targetNumberSize: Double = 40
    static let targetGoalSize: Double = 24
    static let numberScale = 0.6
    static let arrow = "→ "
    static let attentionMark = "! "
    static let noValue = "—"
    static let decideTitle = "Para decidir"
    static let record = "RP"
    static let headlineInFormat = "%@ %@."
    static let headlineCompletedFormat = "%d provas concluídas."
    static let headlineCompletedOne = "1 prova concluída."
    static let headlinePendingFormat = "%d provas para decidir."
    static let headlinePendingOne = "1 prova para decidir."
    static let manageGoals = "Gerenciar metas"
    static let heroNumberSize: Double = 52
    static let startFormat = "largada %@"
    static let noGoalShort = "Sem meta cadastrada."
    static let todayPredictionFormat = "A previsão de hoje é %@."
    static let okMark = "✓"
    static let dangerMark = "✕ "
    static let activityTitle = "Atividade"
    static let editSymbol = "pencil"
    static let shareSymbol = "square.and.arrow.up"
    static let moreSymbol = "ellipsis"
    static let moreLabel = "Mais opções"
    static let noResultSentence = "Sem resultado."
    static let recordSentenceFormat = "Recorde pessoal nos %@."
    static let resultDone = "Prova concluída."
    static let raceDayStrategyTitle = "No dia · estratégia por km"
    static let checklistAttentionMark = "atenção"
    static let checklistMissingMark = "falta"
    static let predictionGapFormat = "Previsão %@."
    static let shortDateFormat = "%02d/%02d"
    static let goalTarget = "da meta"
    static let eveTarget = "da previsão da véspera"
    static let onGoal = "na meta"
    static let onEve = "igual à previsão da véspera"
    static let aboveFormat = "%@ acima %@"
    static let belowFormat = "%@ abaixo %@"
    static let captionSeparator = " · "
    static let readySection = "Estou pronto?"
    static let taperSection = "Semana da prova"
    static let inDaysFormat = "em %d dias"
    static let inOneDay = "amanhã"
    static let raceToday = "hoje"
    static let eveShort = "véspera"
    static let resultShort = "resultado"
    static let splitsDivergingTitle = "Parciais por km"
    static let splitsChartHeight: Double = 150
    static let splitsAverageFormat = "média %@/km"
    static let selectRace = "Escolha uma prova na lista."
    static let strategyBarsHeight: Double = 120
    static let upcomingTitle = "Próximas"
    static let completedTitle = "Concluídas"
    static let candidatesTitle = "Parece prova?"
    static let confirmCandidate = "É prova"
    static let declineCandidate = "Não é"
    static let candidateHeartRateUnit = "bpm"
    static let emptyTitle = "Nenhuma prova cadastrada"
    static let emptyList = "Cadastre a próxima prova para ver a previsão e a estratégia."
    static let emptyAction = "Nova prova"
    static let addRace = "Nova prova"
    static let addMenuLabel = "Nova prova ou meta"
    static let addSymbol = "plus"
    static let addRaceSymbol = "flag.checkered"
    static let addGoalSymbol = "target"
    static let rowVerticalPadding: CGFloat = 12

    static func rowCaption(_ row: RaceRowData) -> String {
        let extra = row.resultText == nil ? row.detailText : row.distanceText
        return [row.dateText, extra].compactMap { $0 }.joined(separator: captionSeparator)
    }
    static let editRace = "Editar"
    static let noResult = "sem resultado"
    static let blockAnchor = "prova-bloco"
    static let endAnchor = "prova-fim"

    static let distanceMeters: [RaceDistanceOption: Double] = [
        .five: 5_000,
        .ten: 10_000,
        .half: 21_097.5,
        .full: 42_195,
    ]
    static let distanceTitles: [RaceDistanceOption: String] = [
        .five: "5 km",
        .ten: "10 km",
        .half: "21,1 km",
        .full: "42,2 km",
        .other: "outra",
    ]
    static let distanceTolerance = 0.5
    static let resultDistanceTolerance = 0.10
    static let sameDistanceTolerance = 0.02
    static let metersPerKm = 1_000.0
    static let secondsPerMinute = 60.0
    static let secondsPerHour = 3_600.0
    static let checklistPeriod = MetricPeriod.sixMonths
    static let blockWeeks = 12
    static let recentWeeks = 4
    static let daysPerWeek = 7
    static let blockFetchExtraDays = 35
    static let loadHistoryDays = 455

    static let assessmentWords: [GoalAssessment: String] = [
        .easy: "tranquila",
        .challenging: "desafiadora",
        .aggressive: "agressiva",
    ]
    static let referenceRaceDay = "da projeção para o dia"
    static let referenceToday = "da previsão de hoje"
    static let assessmentFormat = "Meta %@: %@%% %@ %@."
    static let below = "abaixo"
    static let above = "acima"
    static let comparedRaceDay = "Comparado com a projeção no dia da prova."
    static let comparedToday = "Comparado com a previsão de hoje (sem projeção para o dia)."
    static let noPredictionForGoal = "Sem previsão para comparar com a meta."

    static let goalLabel = "meta"
    static let raceDayLabel = "no dia da prova"
    static let noGoal = "Sem meta cadastrada. Edite a prova para definir uma."

    static let targetPrefix = "alvo"
    static let targetSources: [StrategyTargetSource: String] = [
        .raceDayProjection: "projeção no dia",
        .todayPrediction: "previsão hoje",
        .goal: "meta",
        .frozen: "congelado em",
    ]
    static let strategyHeaders = ["km", "trecho", "incl.", "pace", "acum."]
    static let strategyFootnote = "Toque num km para fixar um pace manual; os demais se ajustam para fechar o alvo."
    static let strategyNoGPX = "Sem altimetria: estratégia plana. Importe o GPX da prova para ajustar pela inclinação."
    static let strategyInfeasible = "Os paces manuais não fecham com o alvo atual. Limpe os paces manuais para recalcular."
    static let strategyNoTarget = "Sem previsão nem meta, não dá para montar a estratégia."
    static let clearManual = "Limpar paces manuais"
    static let recalculateAll = "Recalcular tudo"
    static let paceEditorCaptionFormat = "km %d · %@ · plano %@"
    static let paceEditorSaveFormat = "Fixar %@ no km %d"
    static let paceEditorNumberSize: Double = 46
    static let paceEditorWheelHeight: Double = 140
    static let paceEditorHeight: Double = 440
    static let strategyRowPadding: Double = 12
    static let paceEditorClear = "Soltar este km"
    static let cancel = "Cancelar"
    static let minPaceSeconds = 150
    static let maxPaceSeconds = 600
    static let climbLabel = "subida"
    static let altitudeChartHeight: Double = 50
    static let altitudeChartSamples = 200
    static let altitudeChartFloor: Double = 5

    static let blockTitle = "Bloco semana a semana"
    static let blockLegend = "sólido: feito · tracejado: projeção pela média das últimas 4 semanas"
    static let blockLegendWithLong = "sólido: feito · tracejado: projeção pela média de 4 semanas · linha fina: longão da semana"
    static let blockChartHeight: Double = 90
    static let blockReadingFormat = "Semana %d de %d do bloco. Média de %@ km nas últimas 4 semanas; maior semana do bloco com %@ km. Longão mais longo de %@ km para um alvo de %@ km. As semanas que faltam são projeção, não plano."
    static let blockReadingBeforeFormat = "O bloco de 12 semanas começa em %d semanas. Média de %@ km nas últimas 4 semanas."

    static let checklistTitle = "Checklist de prontidão"
    static let checklistTitles: [ChecklistKind: String] = [
        .vo2max: "VO2max vs início do bloco",
        .longRun: "Longão mais longo vs alvo",
        .thresholdPace: "Limiar vs meta",
        .hrv: "HRV vs base",
        .raceDayForm: "Forma no dia da prova (projeção)",
    ]
    static let checklistMissing: [ChecklistKind: String] = [
        .vo2max: "sem VO2max nas corridas do bloco",
        .longRun: "sem corridas no bloco",
        .thresholdPace: "sem meta ou sem treinos de limiar",
        .hrv: "sem HRV da noite",
        .raceDayForm: "sem carga suficiente para projetar",
    ]

    static let checklistCountFormat = "%d de %d"
    static let weeklyVolumeTargets: [(upTo: Double, km: Double)] = [(5_500, 25), (11_000, 30), (22_000, 40), (.infinity, 55)]
    static let racePaceVolumeRatio = 0.7
    static let racePaceFaster = 10.0
    static let racePaceSlower = 5.0
    static let fullSplitRatio = 0.99
    static let tuneUpDistanceRatio = 0.95
    static let tuneUpPaceMargin = 10.0
    static let weeklyVolumeTitle = "Volume médio de %@ km/semana"
    static let weeklyVolumeDetail = "Média das últimas 4 semanas: %@ km."
    static let weeklyVolumeMissing = "sem corridas nas últimas 4 semanas"
    static let racePaceTitle = "Treino no pace de prova"
    static let racePaceDetail = "%@ km a %@ no bloco. Alvo: %@ km."
    static let racePaceMissing = "sem meta nem projeção para definir o pace de prova"
    static let tuneUpTitle = "Simulado de %@ km"
    static let tuneUpDetail = "%@, %@ km a %@."
    static let thresholdDetail = "limiar %@ aponta %@ · meta %@"
    static let tuneUpMissing = "Nenhum treino de %@ km forte no bloco."
    static let courseChecklistTitle = "Percurso da prova"
    static let courseDetail = "%@ km · +%d m de subida acumulada."
    static let courseMissing = "sem percurso: importe do Garmin em Editar"
    static let goalTitle = "Meta cadastrada"
    static let goalDetail = "%@ · prioridade %@."
    static let goalMissing = "sem meta: a estratégia usa a projeção"

    static let predictionChartTitle = "Previsão até a prova"

    static let noEvePrediction = "sem previsão da véspera"
    static let lessonTitle = "O que a prova ensinou"
    static let lessonNextTitle = "Para a próxima"
    static let suggestionNote = "Atividade sugerida: corrida do dia com distância compatível."
    static let useSuggestion = "Usar esta atividade"
    static let chooseActivity = "Escolher atividade"
    static let changeActivity = "Trocar atividade"
    static let unlinkActivity = "Desligar atividade"
    static let pickerTitle = "Atividade da prova"
    static let pickerEmpty = "Nenhuma corrida perto do dia da prova."
    static let pickerWindowDays = 3
    static let noActivity = "Nenhuma corrida no dia da prova com distância compatível."
    static let evenSplitTolerance = 2.0
    static let lessonNoResult = "Sem atividade ligada ao resultado, não há o que comparar."

    static let editorTitleNew = "Nova prova"
    static let editorTitleEdit = "Editar prova"
    static let fieldName = "Nome"
    static let fieldDate = "Data"
    static let fieldHasStart = "Horário de largada"
    static let fieldStart = "Largada"
    static let fieldDistance = "Distância"
    static let fieldCustomKm = "km"
    static let fieldGoal = "Meta (h:mm:ss)"
    static let fieldPriority = "Prioridade"
    static let fieldCity = "Cidade"
    static let distanceOptions = RaceDistanceOption.allCases.map { DSSegmentOption(value: $0, title: distanceTitles[$0] ?? "") }
    static let priorityOptions = RacePriority.allCases.map { DSSegmentOption(value: $0, title: $0.rawValue) }
    static let gpxImport = "Importar GPX"
    static let courseImport = "Importar percurso do Garmin"
    static let stravaRouteImport = "Importar percurso do Strava"
    static let stravaRouteTitle = "Percurso do Strava"
    static let stravaRouteField = "Link da rota"
    static let stravaRoutePlaceholder = "strava.com/routes/…"
    static let stravaRouteHint = "No Strava: rota › Compartilhar › Copiar link. Vale o link do site e o curto do app (strava.app.link)."
    static let stravaRouteUse = "Usar este percurso"
    static let stravaRouteUnnamed = "Rota do Strava"
    static let stravaRouteKm = "km"
    static let stravaRouteGain = "m de subida"
    static let stravaRoutePoints = "pontos"
    static let stravaRouteGainFormat = "+%d"
    static let stravaRouteInvalid = "Esse link não é de uma rota do Strava."
    static let stravaRouteUnavailable = "Rota privada ou removida. Peça para quem criou deixar pública, ou exporte o GPX e use “Importar GPX”."
    static let stravaRouteExpired = "A sessão do Strava expirou. Conecte de novo em Você › Strava."
    static let stravaRouteFailed = "Não carregou a rota. Tente de novo em instantes."
    static let stravaRouteDebounce: Duration = .milliseconds(400)
    static let courseTitle = "Percursos do Garmin"
    static let courseEmpty = "Nenhum percurso no Garmin Connect. Crie um em Treinos e planejamento > Percursos."
    static let courseFailed = "Não carregou os percursos. Confira a conta Garmin em Mais › Garmin."
    static let courseDetailFormat = "%@ km · +%d m"
    static let gpxReplace = "Trocar GPX"
    static let gpxRemove = "Remover GPX"
    static let gpxLoaded = "GPX com %d pontos, %@ km"
    static let gpxInvalid = "Não foi possível ler o arquivo GPX."
    static let gpxNoElevation = "O GPX não tem altitude nos pontos."
    static let targetPaceFormat = "Pace alvo %@"
    static let currentPredictionFormat = "previsão %@ · diferença %@"
    static let save = "Salvar"
    static let delete = "Apagar prova"
    static let deleteConfirm = "Apagar esta prova?"
    static let startTimeFormat = "HH:mm"
}
