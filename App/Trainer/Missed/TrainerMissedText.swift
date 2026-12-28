import Foundation
import Insights
import LoopCore

enum TrainerMissedText {
    static let see = "Ver semana sugerida"
    static let keep = "Deixar como está"
    static let understood = "Entendi"
    static let noFit = "Não cabe de novo nesta semana sem juntar dois treinos fortes. Siga o plano como está."
    static let longStays = "O longão continua %@."
    static let notDone = (masculine: "não foi feito", feminine: "não foi feita", masculinePlural: "não foram feitos", femininePlural: "não foram feitas")

    static func title(_ missed: [TrainerWorkout]) -> String {
        let names = missed.map { "\($0.name.withArticle) de \(weekday($0.day))" }
        guard names.count > 1, let last = names.last else {
            let done = missed.first?.name.agreeing(notDone.masculine, notDone.feminine, notDone.masculinePlural, notDone.femininePlural) ?? notDone.masculine
            return capitalized(names.first ?? "") + " \(done)."
        }
        return capitalized(names.dropLast().joined(separator: ", ")) + " e \(last) não foram feitos."
    }

    static func body(_ suggestion: TrainerMissedSuggestion) -> String {
        guard let fit = suggestion.fit else { return noFit }
        let subject = suggestion.missed.count > 1 ? "Dá para fazer \(fit.workout.name.withArticle) \(on(fit.target))" : "Dá para fazer \(on(fit.target))"
        let place = fit.displaced.map { ", no lugar \(of($0))" } ?? ", que está livre"
        return [subject + place + ".", reason(fit), longLine(fit)].compactMap { $0 }.joined(separator: " ")
    }

    static func rows(_ fit: TrainerMissedFit) -> [TrainerMissedRow] {
        let week = (0..<TrainerConstants.weekdayCount).map { fit.draft.week.adding(days: $0) }
        return week.filter { $0 >= fit.target }.prefix(TrainerMissedConstants.shownDays).map { day in
            let after = fit.draft.workout(on: day)
            let before = day == fit.target ? fit.displaced : after
            return TrainerMissedRow(day: day, before: label(before), after: label(after))
        }
    }

    private static func reason(_ fit: TrainerMissedFit) -> String? {
        let name = fit.workout.name.session
        switch fit.reason {
        case .freeDay, .replacesEasy: return nil
        case .longFirst: return "O longão vem primeiro porque é o treino mais importante da semana."
        case .repeatedMiss: return "O \(name) fica porque também faltou na semana passada."
        case .race(let meters):
            guard let meters else { return "O \(name) fica porque é o que mais pesa na sua meta." }
            let race = "da sua prova de \(kilometers(meters)) km"
            return "O \(name) fica porque é o ritmo mais próximo \(race)."
        }
    }

    private static func kilometers(_ meters: Double) -> String {
        (meters / TrainerConstants.metersPerKilometer).formatted(.number.precision(.fractionLength(0...1)).locale(WorkoutConstants.locale))
    }

    private static func longLine(_ fit: TrainerMissedFit) -> String? {
        guard fit.workout.kind != .long,
              let long = fit.draft.days.first(where: { fit.draft.workout(on: $0)?.kind == .long }) else { return nil }
        return String(format: longStays, on(long))
    }

    static func label(_ workout: TrainerWorkout?) -> String {
        workout.map(\.displayName) ?? TrainerReorderText.rest
    }

    static func of(_ workout: TrainerWorkout) -> String {
        workout.name.ofName
    }

    static func on(_ day: Day) -> String {
        "\(TrainerReorderText.weekdayPreposition(day)) \(weekday(day))"
    }

    static func weekday(_ day: Day) -> String {
        TrainerConstants.weekdayFull[TrainerText.weekday(day)]
    }

    static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }
}
