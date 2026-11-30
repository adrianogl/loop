import Foundation
import Insights
import TrainingCore

enum TrainerAdjustText {
    static let title = "Ajustar plano"
    static let support = "Diga o que mudou. O treinador propõe e você confirma."
    static let close = "Fechar"
    static let fieldLabel = "O que mudou?"
    static let placeholder = "Ex.: viajo quinta, só consigo correr sexta"
    static let send = "Enviar"
    static let weekButton = "Ajustar plano"
    static let weekHint = "Trocar dia, semana leve, dor, pouco tempo ou perguntar"
    static let dayButton = "Ajustar este dia"
    static let dayLabel = "Dia"
    static let proposal = "Proposta"
    static let before = "Antes"
    static let after = "Depois"
    static let discard = "Descartar"
    static let apply = "Aplicar"
    static let applying = "Aplicando..."
    static let thinking = "Montando a proposta..."
    static let watchNote = "Atualiza o relógio depois de aplicar."
    static let noChange = "Nenhum treino muda. O pedido fica registrado no plano."
    static let noDay = "Nenhum treino desta semana em diante pode ser trocado ou editado."
    static let noLightWeek = "Essa semana não pode mais ser marcada como leve."
    static let noSwap = "Esses dias não podem ser trocados: um deles já passou, já foi feito ou é prova."
    static let painRegions = "Regiões com desconforto na força"
    static let from = "Vale a partir de"
    static let untilToggle = "Tem data para acabar"
    static let until = "Até"
    static let thisWeek = "só esta semana"

    static func chip(_ chip: TrainerAdjustChip) -> String {
        switch chip {
        case .swapDay: "Trocar dia"
        case .lighterWeek: "Semana mais leve"
        case .pain: "Estou com dor"
        case .littleTime: "Pouco tempo"
        case .paces: "Mudar paces"
        case .goal: "Mudar prova ou meta"
        case .ask: "Só perguntar"
        }
    }

    static func dayChoice(_ day: Day) -> String {
        "\(TrainerConstants.weekdayFull[TrainerText.weekday(day)]), \(TrainerText.dayMonth(day))"
    }

    static func rowLabel(_ day: Day) -> String {
        "\(TrainerText.weekdayShort(day).capitalized) \(day.day)"
    }

    static func until(_ day: Day) -> String {
        "até \(TrainerText.dayMonth(day))"
    }

    static func hiddenRows(_ count: Int) -> String {
        count == 1 ? "e mais 1 dia" : "e mais \(count) dias"
    }
}
