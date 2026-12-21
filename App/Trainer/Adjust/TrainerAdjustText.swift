import Foundation
import Insights
import LoopCore

enum TrainerAdjustText {
    static let title = "Ajustar plano"
    static let close = "Fechar"
    static let dayStripLabel = "Qual dia?"
    static let otherLabel = "Outra coisa?"
    static let placeholder = "Escreva o que mudou ou pergunte ao treinador"
    static let today = "hoje"
    static let done = "feito"
    static let ask = "Perguntar"
    static let requestChange = "Pedir mudança"
    static let weekButton = "Ajustar plano"
    static let weekHint = "Trocar dia, adiar longão, semana leve, dor, pouco tempo ou perguntar"
    static let dayButton = "Ajustar este dia"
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
    static let recloseButton = "Refazer fechamento"
    static let noReclose = "O fechamento refeito não muda nenhum treino."
    static let chooseDays = "Escolha o que entra em cada dia."
    static let chooseHint = "escolha o que entra"
    static let seeProposal = "Ver proposta"
    static let arrow = " → "
    static let staysSuffix = " fica"
    static let warningMark = "! "
    static let selectedDayFormat = "%@ · %@"
    static let acceptDay = "Aceitar"
    static let keepDay = "Manter"

    static func selectedDay(_ cell: TrainerAdjustDayCell) -> String {
        let weekday = TrainerText.weekdayShort(cell.day)
        let name = weekday.prefix(1).uppercased() + weekday.dropFirst()
        let detail = [cell.title, cell.detail].filter { !$0.isEmpty }.joined(separator: " ")
        return String(format: selectedDayFormat, String(name), detail)
    }

    static func headline(_ summary: String) -> (primary: String, secondary: String?) {
        guard let end = summary.range(of: ". ") else { return (summary, nil) }
        let rest = String(summary[end.upperBound...]).trimmingCharacters(in: .whitespaces)
        return (String(summary[..<end.lowerBound]) + ".", rest.isEmpty ? nil : rest)
    }

    static func applyCount(_ accepted: Int, of total: Int) -> String {
        "Aplicar \(accepted) de \(total)"
    }

    static func recloseNotice(_ index: Int) -> String {
        "A semana \(index) fechou antes da última corrida. Refazer o fechamento analisa a semana inteira de novo e replaneja a próxima."
    }

    static let noPostpone = "O longão desta semana não pode ser adiado: já passou, já foi feito ou não há dia seguinte na mesma semana."

    static func chip(_ chip: TrainerAdjustChip) -> String {
        switch chip {
        case .reorderWeek: "Reorganizar semana"
        case .swapDay: "Trocar dia"
        case .postponeWorkout: "Adiar treino"
        case .postponeLong: "Adiar longão"
        case .lighterWeek: "Semana mais leve"
        case .pain: "Estou com dor"
        case .littleTime: "Pouco tempo"
        case .paces: "Mudar paces"
        case .goal: "Mudar prova ou meta"
        }
    }

    static func groupTitle(_ group: TrainerAdjustGroup) -> String {
        switch group {
        case .days: "Dias"
        case .load: "Carga"
        case .plan: "Plano"
        }
    }

    static func chipDetail(_ chip: TrainerAdjustChip, workout: TrainerWorkout?) -> String? {
        switch chip {
        case .postponeWorkout: "para um dia livre"
        case .swapDay: "com outro treino"
        case .pain: "alivia corrida e força"
        case .littleTime: "encurta o treino"
        case .postponeLong, .reorderWeek, .lighterWeek, .paces, .goal: nil
        }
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

    static func postponeQuestion(_ postpone: TrainerLongPostpone, today: Day) -> String {
        postpone.from < today ? "Não deu para correr?" : "Não dá \(preposition(postpone.from)) \(weekdayName(postpone.from))?"
    }

    static func postponeButton(_ postpone: TrainerLongPostpone) -> String {
        "Fazer \(preposition(postpone.to)) \(weekdayName(postpone.to))"
    }

    static func postponeOnlyThisWeek(longDay: Int) -> String {
        let index = longDay - 1
        return "Só nesta semana. O longão continua \(preposition(index: index)) \(TrainerConstants.weekdayFull[index]) nas próximas."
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

    static let moveButton = "Fazer em outro dia"
    static let moveFootnote = "Vai para um dia de folga até domingo. O treino continua igual."
    static let moveTargetsNote = "Só dias de folga ou rodagem opcional, de hoje até domingo."
    static let noMoveTarget = "Nenhum dia livre até domingo. Para trocar com um dia que tem treino, use Trocar dia."
    static let noMove = "Esse treino não pode ser adiado: já foi feito, já foi adiado, é longão ou prova, ou a semana já fechou."
    static let undoMove = "Desfazer"

    static func moveQuestion(_ day: Day, today: Day) -> String {
        day < today ? "Não deu para correr?" : "Não vai dar \(preposition(day)) \(weekdayName(day))?"
    }

    static func moveTargetsLabel(_ workout: TrainerWorkout) -> String {
        "\(workout.title) de \(weekdayName(workout.day)) vai para"
    }

    static func moveTargetChip(_ target: TrainerMoveTarget) -> String {
        let name = target.kind == .off ? TrainerText.restTitle.lowercased() : target.title
        return "\(rowLabel(target.day)) · \(name)"
    }

    static func moveSummary(_ workout: TrainerWorkout, to: Day, freesDay: Bool, keepsStrength: Bool) -> String {
        let from = weekdayName(workout.day)
        let name = TrainerText.dayName(workout)
        var text = "\(name) de \(from) passa para \(weekdayName(to))."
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
