import Foundation
import Insights
import LoopCore

enum TrainerDoneSwapText {
    private typealias M = TrainerMissedText

    static let see = "Ver semana sugerida"
    static let other = "Foi outro treino"
    static let keep = "Deixar como está"
    static let dayButton = "Fiz outro treino"
    static let dayHint = "diz qual treino da semana foi este"
    static let pickerTitle = "Qual treino você fez?"
    static let none = "Nenhum destes"
    static let noneDetail = "a corrida conta como extra"
    static let pickerNote = "Abre Reorganizar semana já preenchida. Você ajusta, revisa e aplica."
    static let noneNote = "O treino do dia sai dele e pode ir para outro dia da semana."
    static let extraRun = "Corrida extra"
    static let done = "feito ✓"
    static let leavesWeek = (singular: "sai da semana", plural: "saem da semana")
    static let doesNotFit = (singular: "não cabe em outro dia sem juntar dois treinos fortes", plural: "não cabem em outro dia sem juntar dois treinos fortes")
    static let longReason = "O longão vai para %@, para não ficar colado em outro treino forte."

    static func title(_ swap: TrainerDoneSwap) -> String? {
        guard let source = swap.choice.source, let done = swap.done else { return nil }
        return "Você fez \(name(done).withArticle) de \(M.weekday(source.day))."
    }

    static func body(_ swap: TrainerDoneSwap, today: Day) -> String {
        [replacedLine(swap, today: today), longLine(swap)].compactMap { $0 }.joined(separator: " ")
    }

    static func rows(_ swap: TrainerDoneSwap, initial: TrainerReorderDraft) -> [TrainerMissedRow] {
        let doneRow = TrainerMissedRow(day: swap.day, before: M.label(swap.replaced), after: M.label(swap.done), tag: done)
        let changed = swap.draft.days.sorted().map { day in
            TrainerMissedRow(day: day, before: M.label(initial.workout(on: day)), after: M.label(swap.draft.workout(on: day)))
        }.filter(\.changed)
        return ([doneRow] + changed).sorted { $0.day < $1.day }
    }

    static func optionTitle(_ option: TrainerDoneOption) -> String { M.label(option.workout) }

    static func optionDetail(_ option: TrainerDoneOption, outside: Bool) -> String {
        let place = outside ? TrainerReorderText.outside.lowercased() : M.weekday(option.workout.day)
        return "\(place) · \(TrainerText.distance(option.workout.totalMeters))"
    }

    private static func replacedLine(_ swap: TrainerDoneSwap, today: Day) -> String? {
        guard let replaced = swap.replaced else {
            guard let source = swap.choice.source, swap.draft.days.contains(source.day) else { return nil }
            return "\(M.capitalized(M.on(source.day))) fica livre."
        }
        let origin = swap.day == today ? "hoje" : M.weekday(swap.day)
        let name = name(replaced)
        let subject = "\(name.sentenceStart) de \(origin)"
        guard let target = swap.target else {
            let leaves = name.isPlural ? leavesWeek.plural : leavesWeek.singular
            let noFit = name.isPlural ? doesNotFit.plural : doesNotFit.singular
            return easy(replaced.kind) == .easy ? "\(subject) \(leaves)." : "\(subject) \(noFit) e \(leaves)."
        }
        let place = target == today ? "hoje" : target == today.adding(days: 1) ? "amanhã" : M.on(target)
        return easy(replaced.kind) == .easy ? "\(subject) passa para \(destination(target, today: today))." : "\(subject) ainda dá para fazer \(place)."
    }

    private static func longLine(_ swap: TrainerDoneSwap) -> String? {
        swap.longMove.map { String(format: longReason, M.weekday($0)) }
    }

    private static func destination(_ day: Day, today: Day) -> String {
        day == today ? "hoje" : day == today.adding(days: 1) ? "amanhã" : M.weekday(day)
    }

    private static func easy(_ kind: TrainerDayKind) -> TrainerDayKind { kind == .optionalEasy ? .easy : kind }

    private static func name(_ workout: TrainerWorkout) -> TrainerWorkoutName {
        workout.kind == .optionalEasy && workout.variant != .fartlek ? TrainerWorkoutName(kind: .easy) : workout.name
    }
}
