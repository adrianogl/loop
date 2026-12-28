import Foundation
import Insights
import LoopCore

enum TrainerAdjustText {
    static let title = "Ajustar a semana"
    static let placeholder = "Escreva o que mudou ou pergunte"
    static let today = "hoje"
    static let done = "feito"
    static let ask = "Perguntar"
    static let requestChange = "Pedir mudança"
    static let weekButton = "Ajustar a semana"
    static let weekHint = "Mudar de dia, encurtar, reorganizar, aliviar ou perguntar"
    static let proposal = "Proposta"
    static let before = "Antes"
    static let after = "Depois"
    static let discard = "Descartar"
    static let apply = "Aplicar"
    static let applying = "Aplicando..."
    static let thinking = "Montando a proposta..."
    static let watchNote = "Atualiza o relógio depois de aplicar."
    static let noChange = "Nenhum treino muda. O pedido fica registrado no plano."
    static let noDay = "Escolha um dia com treino."
    static let noLightWeek = "Essa semana não pode mais ser marcada como leve."
    static let noSwap = "Esses dias não podem ser trocados: um deles já passou, já foi feito ou é prova."
    static let painRegions = "Regiões com desconforto na força"
    static let from = "Vale a partir de"
    static let untilToggle = "Tem data para acabar"
    static let until = "Até"
    static let thisWeek = "só esta semana"
    static let endWeek = "Encerrar a semana"
    static let recloseButton = "Refazer fechamento"
    static let noReclose = "O fechamento refeito não muda nenhum treino."
    static let chooseDays = "Escolha o que entra em cada dia."
    static let chooseHint = "escolha o que entra"
    static let seeProposal = "Ver proposta"
    static let arrow = " → "
    static let staysSuffix = " fica"
    static let warningMark = "! "
    static let acceptDay = "Aceitar"
    static let keepDay = "Manter"

    static func headline(_ summary: String) -> (primary: String, secondary: String?) {
        guard let end = summary.range(of: ". ") else { return (summary, nil) }
        let rest = String(summary[end.upperBound...]).trimmingCharacters(in: .whitespaces)
        return (String(summary[..<end.lowerBound]) + ".", rest.isEmpty ? nil : rest)
    }

    static func applyCount(_ accepted: Int, of total: Int) -> String {
        "Aplicar \(accepted) de \(total)"
    }

    static func recloseNotice(_ number: Int?) -> String {
        "\(number.map { "A semana \($0)" } ?? "Esta semana") fechou antes da última corrida. Refazer o fechamento analisa a semana inteira de novo e replaneja a próxima."
    }

    static func chip(_ chip: TrainerAdjustChip) -> String {
        switch chip {
        case .changeDay: "Mudar de dia"
        case .editWorkout: "Encurtar ou editar"
        case .reorderWeek: "Reorganizar"
        case .lighterWeek: "Deixar mais leve"
        case .pain: "Estou com dor"
        case .endWeek: endWeek
        }
    }

    static let weekGroup = "Semana inteira"
    static let unmarkLight = "Voltar ao volume normal"
    static let missedMark = "não feito"

    static func workoutTitle(_ cell: TrainerAdjustDayCell) -> String {
        [cell.title, cell.detail].filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func stripWeekday(_ day: Day, today: Day) -> String {
        let label = "\(TrainerText.weekdayShort(day)) \(day.day)"
        return day == today ? "\(label) · \(Self.today)" : label
    }

    static func stripDetail(_ workout: TrainerWorkout?, done: Bool) -> String {
        if done { return Self.done }
        guard let workout, workout.totalMeters > 0 else { return "" }
        return TrainerText.distance(workout.totalMeters)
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

    static func postponeSummary(_ postpone: TrainerLongPostpone, freesDay: Bool, keepsStrength: Bool) -> String {
        let from = weekdayName(postpone.from)
        let to = weekdayName(postpone.to)
        var text = "O longão de \(from) passa para \(to)."
        text += freesDay ? " \(from.capitalized) fica de folga" : " O treino de \(to) vai para \(from)"
        text += keepsStrength ? "; a força de \(from) fica onde está." : "."
        return text
    }

    static func restoreSummary(_ postpone: TrainerLongPostpone) -> String {
        "O longão volta de \(weekdayName(postpone.to)) para \(weekdayName(postpone.from)), como no plano."
    }

    static func postponePublishNote(_ postpone: TrainerLongPostpone, nextIndex: Int?) -> String {
        let week = nextIndex.map { "A semana \($0)" } ?? "A semana seguinte"
        let to = weekdayName(postpone.to)
        return "\(week) sai depois do longão de \(to) ou às 20h de \(to)."
    }

    static let chooseDay = "Escolha o novo dia."
    static let noChangeDay = "Nenhum outro dia desta semana pode receber esse treino."
    static let freeDay = "livre"

    static let undoMove = "Desfazer"
    static let goesTo = (singular: "passa para", plural: "passam para")
    static let leavesWeek = (singular: "sai da semana e fica em Reorganizar", plural: "saem da semana e ficam em Reorganizar")

    static func changeTarget(_ day: Day, occupant: TrainerWorkout, isPastOrigin: Bool, goesBack: Bool) -> String {
        if goesBack { return "Voltar para \(weekdayName(day))" }
        if occupant.kind == .off { return "\(rowLabel(day)) · \(freeDay)" }
        let name = TrainerText.dayName(occupant)
        return "\(rowLabel(day)) · \(isPastOrigin ? "no lugar de" : "troca com") \(name)"
    }

    static func placeMissedSummary(_ workout: TrainerWorkout, to: Day, replacing occupant: TrainerWorkout?) -> String {
        let text = "\(TrainerText.dayName(workout)) de \(weekdayName(workout.day)) \(goes(workout)) \(weekdayName(to))."
        guard let occupant else { return text }
        let leaves = occupant.name.isPlural ? leavesWeek.plural : leavesWeek.singular
        return "\(text) \(TrainerText.dayName(occupant)) de \(weekdayName(to)) \(leaves), se quiser voltar."
    }

    private static func goes(_ workout: TrainerWorkout) -> String {
        workout.name.isPlural ? goesTo.plural : goesTo.singular
    }

    static func moveSummary(_ workout: TrainerWorkout, to: Day, freesDay: Bool, keepsStrength: Bool) -> String {
        let from = weekdayName(workout.day)
        let name = TrainerText.dayName(workout)
        var text = "\(name) de \(from) \(goes(workout)) \(weekdayName(to))."
        if !freesDay { text += " A rodagem opcional de \(weekdayName(to)) vai para \(from)." }
        if keepsStrength { text += " A força de \(from) fica onde está." }
        return text
    }

    static func undoMoveSummary(_ move: TrainerWorkoutMove) -> String {
        "O treino volta de \(weekdayName(move.to)) para \(weekdayName(move.from)), como no plano."
    }

    static func movedTo(_ move: TrainerWorkoutMove) -> String {
        "Adiado para \(weekdayName(move.to))"
    }

    static func longMovedCaption(_ postpone: TrainerLongPostpone) -> String {
        "Longão de \(weekdayName(postpone.from)) foi para \(weekdayName(postpone.to))"
    }

    static func restoreButton(_ postpone: TrainerLongPostpone) -> String {
        "Voltar para \(weekdayName(postpone.from))"
    }

    static func weekdayName(_ day: Day) -> String {
        TrainerConstants.weekdayFull[TrainerText.weekday(day)]
    }

    static func preposition(_ day: Day) -> String {
        preposition(index: TrainerText.weekday(day))
    }

    private static func preposition(index: Int) -> String {
        index >= TrainerAdjustConstants.weekendIndex ? "no" : "na"
    }

    static func hiddenRows(_ count: Int) -> String {
        count == 1 ? "e mais 1 dia" : "e mais \(count) dias"
    }
}
