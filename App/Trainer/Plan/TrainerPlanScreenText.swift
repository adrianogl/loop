import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

enum TrainerPlanScreenText {
    static let subtitle = "Para mudar algo pontual, use Ajustar plano na aba Treinos."
    static let planGroup = "Plano"
    static let currentCycle = "Ciclo atual"
    static let noChanges = "nenhuma"
    static let buildGroup = "Como o treinador monta a semana"
    static let goalRow = "Meta"
    static let weekRow = "Semana"
    static let noPlan = "nenhum"
    static let strengthPlanGroup = "Plano de força"
    static let trainingsGroup = "Treinos"
    static let painValue = "ajustar o plano"
    static let noStrengthPlan = "Plano do treinador"
    static let watchGroup = "Seu relógio"
    static let onWatchGroup = "No relógio"
    static let appleSendGroup = "Treinos no Apple Watch"
    static let onWatchRow = "No relógio"
    static let runLabel = "Corrida"
    static let daysSection = "Dias do plano"
    static let daysLegend = "▮ corrida · ▨ longão · ┆ folga"
    static let changeDays = "Mudar dias"
    static let daysTitle = "Dias de corrida"
    static let daysValidity = "Vale da próxima semana em diante."
    static let daysFooter = "Abre os mesmos cartões de dias do plano: corridas por semana, folgas e dia do longão. Vale da próxima semana em diante."
    static let publishSection = "Publicação no Garmin"
    static let publishFrom = "Publicar a semana a partir de"
    static let publishFooter = "Com o longão no fim da semana, publica assim que ele sincroniza ou a partir deste horário. Com o longão no meio da semana, publica no último dia, a partir deste horário."
    static let runSource = "Treinador"
    static let runDays = "Dias de corrida"
    static let long = "Longão"
    static let zones = "Zonas e paces"
    static let lightWeeks = "Semanas leves"
    static let noLightWeeks = "nenhuma"
    static let outAndBack = "ida e volta"
    static let editRun = "Editar plano de corrida"
    static let newRun = "Criar novo plano de corrida"
    static let editPaces = "Editar paces"
    static let strengthLabel = "Força"
    static let noStrengthTitle = "Sem plano de força"
    static let mfitParallel = "MFIT continua em paralelo"
    static let trainerRow = "Treinador"
    static let mfitRow = "MFIT"
    static let readOnly = "só leitura"
    static let builderRow = "Quem monta"
    static let editStrength = "Editar plano de força"
    static let newStrength = "Criar plano de força"
    static let strengthDetail = "Treinos de força"
    static let garmin = "Garmin"
    static let appleWatch = "Apple Watch"
    static let sending = "enviando…"
    static let runToggle = "Enviar corrida"
    static let strengthToggle = "Enviar força"
    static let appleNote = "Os treinos vão para o app Exercício do Apple Watch."
    static let sendDetail = "Ver o que vai para o relógio"
    static let cycleAnalysis = "Análise do ciclo"
    static let close = "Fechar"
    static let markLight = "Marcar"
    static let unmarkLight = "Desmarcar"
    static let lightWeekMessage = "O plano é refeito dali em diante."
    static let selectedMark = "✓"
    static let lightLabel = "leve"
    static let doneLabel = "feita"
    static let nowLabel = "agora"
    static let lightWeeksIntro = "Uma semana leve vira recuperação. O plano é refeito dali em diante."

    static func longModeDetail(_ mode: TrainerLongMode) -> String {
        mode == .blocks ? "pausas curtas entre trechos" : "sem pausa, no ritmo do longão"
    }

    static func lightWeekQuestion(index: Int?, marking: Bool) -> String {
        let week = index.map(lightWeek) ?? "esta semana"
        return marking ? "Marcar \(week) como semana leve?" : "Desmarcar \(week) como semana leve?"
    }

    static func until(_ day: Day) -> String { "até \(StrengthPlanText.shortDate(day))" }
    static func ended(_ day: Day) -> String { "terminou \(StrengthPlanText.shortDate(day))" }
    static func threshold(_ pace: Double) -> String { "limiar \(WorkoutFormat.clock(pace))/km" }
    static func lightWeek(_ index: Int) -> String { "S\(index)" }
    static func minutes(_ low: Int, _ high: Int) -> String { low == high ? "\(low) min" : "\(low)–\(high) min" }
    static func changesThisWeek(_ count: Int) -> String { "\(count) nesta semana" }
}
