import Foundation
import LoopCore

enum WeekStartText {
    static let title = "Semana"
    static let startSection = "Começa em"
    static let footer = "Vale para o plano, o placar, os gráficos, a publicação no Garmin, o e-mail da semana e o km da semana no mostrador. Os outros aparelhos da conta recebem a mesma opção."
    static let garminSection = "Conta Garmin"
    static let garminFirstDay = "Primeiro dia no Garmin"
    static let checkingBadge = "conferindo"
    static let adjustingBadge = "ajustando"
    static let differentBadge = "diferente"
    static let unreadableBadge = "sem resposta"
    static let notConnectedBadge = "não conectado"
    static let checking = "Conferindo a conta Garmin…"
    static let adjusting = "Ajustando a conta Garmin…"
    static let adjustingDetail = "Logo depois de trocar a opção"
    static let checkedRecently = "Conferido agora há pouco"
    static let checkedAtFormat = "Conferido às %@"
    static let manualPath = "Não consegui mudar daqui. No Garmin Connect: Mais › Configurações › Configurações do usuário › Primeiro dia da semana."
    static let unreadable = "Não consegui conferir a conta Garmin"
    static let unreadableDetail = "Sem resposta da Garmin agora. O app e o mostrador seguem a opção."
    static let retry = "Tentar de novo"
    static let failed = "Não consegui mudar a conta Garmin"
    static let differsDetail = "O app e o mostrador seguem a opção do app; o calendário do relógio segue a conta Garmin."
    static let notConnected = "Garmin não conectado"
    static let notConnectedDetail = "O app e o mostrador seguem a opção; o calendário do relógio segue a conta Garmin."

    static func option(_ start: WeekStart) -> String {
        switch start {
        case .monday: "Segunda"
        case .sunday: "Domingo"
        }
    }

    static func matching(_ start: WeekStart) -> String {
        switch start {
        case .monday: "Também começa na segunda"
        case .sunday: "Também começa no domingo"
        }
    }

    static func differs(_ garmin: WeekStart) -> String {
        switch garmin {
        case .monday: "A conta Garmin começa na segunda"
        case .sunday: "A conta Garmin começa no domingo"
        }
    }

    static func use(_ start: WeekStart) -> String {
        switch start {
        case .monday: "Usar segunda na Garmin"
        case .sunday: "Usar domingo na Garmin"
        }
    }

    static func notice(_ status: WeekGarminStatus) -> (title: String, text: String)? {
        switch status {
        case .differs(let garmin): (differs(garmin), differsDetail)
        case .failed(let garmin): (garmin.map(differs) ?? failed, manualPath)
        case .unreadable: (unreadable, unreadableDetail)
        default: nil
        }
    }

    static func action(_ status: WeekGarminStatus, start: WeekStart) -> String {
        if case .differs = status { return use(start) }
        return retry
    }

    static func checked(_ date: Date, now: Date = .now) -> String {
        guard now.timeIntervalSince(date) > WeekStartConstants.recentCheckSeconds else { return checkedRecently }
        return String(format: checkedAtFormat, date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(WorkoutConstants.locale)))
    }

    static func badge(_ text: String) -> String { text.prefix(1).lowercased() + text.dropFirst() }

    static func stripLabels(_ start: WeekStart) -> [String] {
        start.ordered(TrainerConstants.weekdayShort).map { $0.uppercased() }
    }
}
