import Foundation
import Insights
import Metrics

enum TodayAnswerText {
    static let restToday = "Folga hoje."
    static let todayFormat = "%@ hoje."
    static let todayDistanceFormat = "%@ hoje, %@ km."
    static let doneFormat = "%@ %@."
    static let done = (masculine: "feito", feminine: "feita", masculinePlural: "feitos", femininePlural: "feitas")
    static let liveStrength = "Força agora."
    static let noPlan = "Sem plano de corrida."
    static let tomorrowFormat = "Amanhã, %@."
    static let tomorrowDistanceFormat = "Amanhã, %@ de %@ km."
    static let tomorrowAndStrengthFormat = "Amanhã, %@ e força."
    static let tomorrowStrength = "Amanhã, força."
    static let tomorrowNothing = "Nada planejado para amanhã."
    static let waiting = "A nota sai quando a noite chegar."
    static let missingNight = "Sem dados desta noite."
    static let previewFormat = "Prévia: deve dar %@."
    static let verdicts: [ReadinessVerdict: String] = [
        .hard: "Pode treinar forte.",
        .moderate: "Pede treino moderado.",
        .rest: "O corpo pede descanso.",
    ]
    static let lastRunToday = "Último treino hoje."
    static let lastRunYesterday = "Último treino ontem."
    static let lastRunFormat = "Último treino há %d dias."
    static let distanceMarker = "km"
    static let runFallback = "Treino"

    static func answer(_ input: TodayAnswerInput) -> TodayAnswer {
        if let live = input.liveStrength {
            return TodayAnswer(primary: liveStrength, secondary: live.isEmpty ? nil : live + ".")
        }
        if !input.hasPlan, input.today == nil, input.tomorrow == nil {
            return TodayAnswer(primary: noPlan, secondary: lastRun(input.daysSinceLastRun))
        }
        if let today = input.today {
            if input.todayDone {
                return TodayAnswer(primary: doneLine(today), secondary: tomorrow(input))
            }
            let line = readiness(input)
            return TodayAnswer(primary: todayLine(today), secondary: line, tellsReadiness: line != nil)
        }
        return TodayAnswer(primary: restToday, secondary: tomorrow(input))
    }

    static func todayLine(_ workout: TodayAnswerWorkout) -> String {
        guard let km = workout.kilometers, km > 0, !workout.name.lowercased().contains(distanceMarker) else {
            return String(format: todayFormat, workout.name)
        }
        return String(format: todayDistanceFormat, workout.name, distance(km))
    }

    static func doneLine(_ workout: TodayAnswerWorkout) -> String {
        let agreed = TrainerWorkoutName(title: workout.name)?.agreeing(done.masculine, done.feminine, done.masculinePlural, done.femininePlural)
        return String(format: doneFormat, workout.name, agreed ?? done.masculine)
    }

    static func tomorrow(_ input: TodayAnswerInput) -> String {
        guard let workout = input.tomorrow else {
            if input.tomorrowStrength { return tomorrowStrength }
            return input.tomorrowHidden ? TrainerVisibleWeekText.hiddenTomorrow : tomorrowNothing
        }
        let name = lowered(workout.name)
        if input.tomorrowStrength { return String(format: tomorrowAndStrengthFormat, name) }
        guard let km = workout.kilometers, km > 0, !name.contains(distanceMarker) else { return String(format: tomorrowFormat, name) }
        return String(format: tomorrowDistanceFormat, name, distance(km))
    }

    static func readiness(_ input: TodayAnswerInput) -> String? {
        switch input.stage {
        case .waiting: return waiting
        case .missingNight: return missingNight
        case .preview:
            return input.verdict.flatMap { TodayConstants.verdictShort[$0] }.map { String(format: previewFormat, $0) }
        case .final, .unavailable:
            return input.verdict.flatMap { verdicts[$0] }
        }
    }

    static func lastRun(_ days: Int?) -> String? {
        guard let days, days >= 0 else { return nil }
        switch days {
        case 0: return lastRunToday
        case 1: return lastRunYesterday
        default: return String(format: lastRunFormat, days)
        }
    }

    private static func lowered(_ name: String) -> String {
        guard let first = name.first else { return name }
        let rest = name.dropFirst()
        if rest.first?.isUppercase == true || rest.first?.isNumber == true { return name }
        return first.lowercased() + rest
    }

    private static func distance(_ km: Double) -> String {
        TodayText.decimal(km, fractionDigits: km.rounded() == km ? 0 : 1)
    }
}
