import Foundation
import Insights
import LoopCore

enum WeeklyPublishText {
    private typealias C = WeeklyPublishConstants

    static let emailDone = "Resumo no seu e-mail."
    static let nextPublishTitle = "Próxima publicação"
    static let longWorkout = "o longão"
    static let lastWorkout = "o treino"

    static func nextPublish(_ anchor: WeeklyPublishAnchor, minutes: Int) -> String {
        let full = weekdayFull(anchor.day.isoWeekday)
        guard anchor.isRun else { return "\(full) às \(time(minutes))" }
        let workout = anchor.isLong ? longWorkout : lastWorkout
        if anchor.postponed { return "após \(workout) de \(full)\nou às \(time(minutes)) de \(full)" }
        return "após \(workout) de \(TrainerConstants.weekdayShort[anchor.day.isoWeekday - 1])\nou às \(time(minutes))"
    }

    static func onAnchorDay(_ weekday: Int) -> String {
        let article = weekday >= C.saturdayISOWeekday ? "No" : "Na"
        return "\(article) \(weekdayFull(weekday))"
    }

    static func weekdayFull(_ weekday: Int) -> String {
        TrainerConstants.weekdayFull[weekday - 1]
    }

    static func time(_ minutes: Int) -> String {
        let hour = minutes / C.minutesPerHour
        let minute = minutes % C.minutesPerHour
        return minute == 0 ? "\(hour)h" : String(format: "%dh%02d", hour, minute)
    }
    static let emailToggle = "E-mail com a semana"
    static let confirmEmail = "Confirme seu e-mail para receber"
    static let mondayWeekNote = "Só a semana atual fica no relógio, de segunda a sábado (domingo entra se tiver treino). A semana anterior sai da Garmin quando a nova é publicada."
    static let sundayWeekNote = "Só a semana atual fica no relógio, de domingo a sábado. A semana anterior sai da Garmin quando a nova é publicada."

    static func weekNote(_ start: WeekStart = .current) -> String {
        start == .monday ? mondayWeekNote : sundayWeekNote
    }
    static let sendFailedTitle = "O último envio ao relógio falhou"
    static let sendFailedHint = "Abra Mais › Relógio para enviar de novo."

    static func sendFailed(_ failure: TrainerSendFailure) -> String {
        let count = failure.failed == 1 ? "1 treino não foi" : "\(failure.failed) treinos não foram"
        let reason = failure.reason.map { ": \($0)" } ?? ""
        return "\(count) para o relógio\(reason). \(sendFailedHint)"
    }

    static func km(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded == rounded.rounded() { return String(Int(rounded)) }
        return String(format: "%.1f", rounded).replacingOccurrences(of: ".", with: ",")
    }

    static func range(_ first: Day, _ last: Day) -> String {
        first.month == last.month ? "\(first.day) a \(last.day)/\(last.month)" : "\(first.day)/\(first.month) a \(last.day)/\(last.month)"
    }

    static func weekLabel(index: Int?, total: Int? = nil, first: Day, last: Day) -> String {
        guard let index else { return "Semana \(range(first, last))" }
        guard let total else { return "Semana \(index) · \(range(first, last))" }
        return "Semana \(index) de \(total) · \(range(first, last))"
    }

    static func weekday(_ day: Day) -> String {
        let short = TrainerText.weekdayShort(day)
        return short.prefix(1).uppercased() + short.dropFirst() + " \(day.day)"
    }

    static func shortDay(_ day: Day) -> String {
        "\(TrainerText.weekdayShort(day)) \(day.day)/\(day.month)"
    }

    static func cardRange(_ first: Day, _ last: Day) -> String {
        "\(shortDay(first)) a \(shortDay(last))"
    }

    static func workouts(_ count: Int) -> String {
        switch count {
        case 0: "nenhum treino"
        case 1: "1 treino"
        default: "\(count) treinos"
        }
    }

    static func weekTitle(index: Int?, first: Day) -> String {
        guard let index else { return "Semana de \(first.day)/\(first.month)" }
        return "Semana \(index)"
    }

    static func onWatchTitle(index: Int?, first: Day) -> String {
        "\(weekTitle(index: index, first: first)) no relógio"
    }

    static func noticeTitle(index: Int?, count: Int) -> String {
        let week = index.map { "Semana \($0)" } ?? "Semana nova"
        return count > 0 ? "\(week) no relógio" : "\(week) publicada"
    }

    static func noticeBody(count: Int, first: Day, last: Day, closedIndex: Int?, doneKm: Double, plannedKm: Double?, email: Bool) -> String {
        var parts: [String] = []
        if count > 0 {
            let days = "de \(TrainerText.weekdayShort(first)) a \(TrainerText.weekdayShort(last))"
            parts.append("\(workouts(count).prefix(1).uppercased())\(workouts(count).dropFirst()) \(days).")
        }
        let week = closedIndex.map { "A semana \($0)" } ?? "A semana passada"
        let total = plannedKm.map { "\(km(doneKm)) de \(km($0)) km" } ?? "\(km(doneKm)) km"
        parts.append("\(week) fechou com \(total).")
        if email { parts.append(emailDone) }
        return parts.joined(separator: " ")
    }

    static func phaseName(_ phase: TrainerPhase) -> String? {
        TrainerText.phases.first { $0.0 == phase }?.1
    }
}
