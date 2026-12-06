import RemoteSync

enum WatchFaceLayoutText {
    static let section = "Mostrador"
    static let middle = "Coluna do meio"
    static let footer = "Rodapé"
    static let nextWeek = "Próxima semana no fim de semana"
    static let seconds = "Segundos"
    static let weather = "Clima e bateria"
    static let note = "Chega ao relógio no próximo sync do mostrador, em até 15 minutos."

    static func middleName(_ middle: WatchFaceMiddle) -> String {
        switch middle {
        case .vo2: "VO2 máx"
        case .race: "Prova"
        case .workout: "Treino"
        }
    }

    static func footerName(_ footer: WatchFaceFooter) -> String {
        switch footer {
        case .agenda: "Agenda"
        case .workout: "Treino"
        case .race: "Prova"
        }
    }
}
