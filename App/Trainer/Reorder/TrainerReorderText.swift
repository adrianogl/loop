import Foundation
import Insights
import LoopCore

enum TrainerReorderText {
    static let title = "Reorganizar semana"
    static let support = "Arraste para trocar de dia. O treino continua igual."
    static let suggestionSupport = "Sugestão do treinador. Arraste se quiser mudar."
    static let alteredWeek = "Semana alterada por você"
    static let restore = "Voltar à original"
    static let notDone = "não feito"
    static let cancel = "Cancelar"
    static let undo = "Desfazer"
    static let flagMark = "! "
    static let cleanLine = "✓ Nenhum treino forte colado no outro, e nenhum na véspera do longão."
    static let outside = "Fora da semana"
    static let outsideNote = "Treino e força que ficarem aqui saem da semana: não vão ao relógio nem contam como perdidos."
    static let missedNote = "Treino que passou sem corrida continua contando como não feito se ficar aqui."
    static let emptyOutside = "Arraste para cá o que não vai dar para fazer."
    static let rest = "Folga"
    static let done = "feito"
    static let today = "hoje"
    static let light = "leve"
    static let hard = "forte"
    static let clean = "Nenhum treino forte colado no outro, e nenhum na véspera do longão."
    static let warningFootnote = "O aviso não impede de seguir."
    static let review = "Revisar mudanças"
    static let reviewTitle = "Antes × depois"
    static let back = "Voltar"
    static let before = "Antes"
    static let after = "Depois"
    static let strength = "Força"
    static let strengthPrefix = "Força · "
    static let apply = "Aplicar"
    static let applying = "Aplicando..."
    static let watchNote = "Vai ao relógio quando você aplicar."
    static let strengthOutsideNote = "Força fora da semana não conta como sessão perdida."
    static let nextWeekNote = "A semana que vem continua como está."
    static let moveTo = "Mover para"
    static let removeFromWeek = "Tirar da semana"
    static let noDays = "Não há dia desta semana que ainda possa mudar."
    static let stays = " fica"
    static let noChange = "Nenhum treino de corrida muda de dia."
    static let reviewHeadlineLimit = 3

    static func dayName(_ day: Day) -> String {
        let name = TrainerConstants.weekdayFull[TrainerText.weekday(day)]
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    static func shortDay(_ day: Day) -> String {
        TrainerText.weekdayShort(day).prefix(1).uppercased() + TrainerText.weekdayShort(day).dropFirst()
    }

    static func origin(_ day: Day) -> String {
        "era \(TrainerConstants.weekdayFull[TrainerText.weekday(day)])"
    }

    static func missed(_ day: Day) -> String {
        "não feito \(weekdayPreposition(day)) \(TrainerConstants.weekdayFull[TrainerText.weekday(day)])"
    }

    static func changedCaption(_ count: Int) -> String {
        count == 1 ? "dia muda" : "dias mudam"
    }

    static func weekLabel(_ index: Int) -> String { "semana \(index)" }

    static func weekdayLabel(_ day: Day) -> String { TrainerText.weekdayShort(day) }

    static func reviewHeadline(_ rows: [TrainerAdjustRow]) -> String {
        guard !rows.isEmpty else { return noChange }
        let parts = rows.prefix(reviewHeadlineLimit).map { row in
            "\(row.after.title) \(weekdayPreposition(row.day)) \(TrainerConstants.weekdayFull[TrainerText.weekday(row.day)])"
        }
        let text = parts.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst() + "."
    }

    static func strengthTitle(_ name: String, minutes: Int) -> String {
        "\(strengthPrefix)\(name) \(minutes) min"
    }

    static func strengthPlace(_ day: Day?) -> String {
        day.map { "\(shortDay($0)) \(TrainerText.dayMonth($0))" } ?? outside.lowercased()
    }

    static func moveOption(_ day: Day) -> String {
        "\(dayName(day)), \(TrainerText.dayMonth(day))"
    }

    static func weekdayPreposition(_ day: Day) -> String {
        day.isoWeekday >= TrainerAdjustConstants.weekendIndex + 1 ? "no" : "na"
    }
}
