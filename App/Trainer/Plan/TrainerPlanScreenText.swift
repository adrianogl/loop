import Foundation
import Insights
import TrainingCore
import WorkoutAnalysis

enum TrainerPlanScreenText {
    static let subtitle = "O que o treinador usa para montar a semana."
    static let runLabel = "Corrida"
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
    static let watchLabel = "Relógio"
    static let garmin = "Garmin"
    static let appleWatch = "Apple Watch"
    static let noWorkouts = "Nenhum treino no relógio"
    static let oneWorkout = "1 treino no relógio"
    static let workoutsFormat = "%d treinos no relógio"
    static let today = "hoje"
    static let sending = "enviando…"
    static let runToggle = "Enviar corrida"
    static let strengthToggle = "Enviar força"
    static let advisoryNote = "Corrida desligada enquanto você segue a assessoria."
    static let onlyApp = "Só mexe nos treinos que o app criou."
    static let appleNote = "Os treinos vão para o app Exercício do Apple Watch."
    static let sendDetail = "Ver o que vai para o relógio"
    static let cycleAnalysis = "Análise do ciclo"
    static let close = "Fechar"
    static let markLight = "Marcar"
    static let unmarkLight = "Desmarcar"
    static let lightWeekMessage = "O plano é refeito dali em diante."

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

    static func watchTitle(_ count: Int) -> String {
        switch count {
        case 0: noWorkouts
        case 1: oneWorkout
        default: String(format: workoutsFormat, count)
        }
    }

    static func period(first: Day, last: Day) -> String {
        guard last > first else { return today }
        return "até \(TrainerText.weekdayShort(last)), \(last.day)/\(last.month)"
    }

    static func updated(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.hour, .minute, .day, .month], from: date)
        let time = String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        if calendar.isDate(date, inSameDayAs: now) { return "atualizado hoje às \(time)" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return "atualizado ontem às \(time)"
        }
        return "atualizado em \(parts.day ?? 0)/\(parts.month ?? 0) às \(time)"
    }
}
