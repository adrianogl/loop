import Foundation
import Insights
import LoopCore

enum TrainerEndWeekText {
    static let notDone = "Não feito"
    static let open = "Aberta"
    static let ended = "Encerrada"
    static let watchNote = "Atualiza o relógio depois de encerrar."
    static let phoneNote = "O relógio e o e-mail da semana saem pelo iPhone, na próxima vez que ele sincronizar."
    static let otherWatchNote = "O e-mail da semana sai em seguida. O relógio atualiza pelo aparelho que está conectado à conta Garmin."

    static func sendNote(sendsHere: Bool, hasGarmin: Bool) -> String {
        guard sendsHere else { return phoneNote }
        return hasGarmin ? watchNote : otherWatchNote
    }

    static let hintNow = "A próxima sai agora"
    static let unavailable = "Esta semana já foi encerrada."
    static let notReady = "Não deu para calcular agora. Tente de novo em instantes."

    static func hint(waitsUntil minutes: Int?) -> String {
        guard let minutes else { return hintNow }
        let article = minutes / WeeklyPublishConstants.minutesPerHour == 1 ? "a" : "as"
        return "\(hintNow), sem esperar \(article) \(WeeklyPublishText.time(minutes))"
    }

    static func week(_ number: Int?) -> String {
        number.map { "Semana \($0)" } ?? "Semana"
    }

    static func summary(_ number: Int?, next: TrainerWeek?) -> String {
        let first = number.map { "Encerrar a semana \($0) agora." } ?? "Encerrar a semana agora."
        guard let next else { return first }
        return "\(first) \(next.number.map { "A semana \($0)" } ?? "A próxima") sai em seguida."
    }

    static func kilometers(done: Double, planned: Double?) -> String {
        let done = TrainerText.kilometersNumber(done)
        return planned.map { "\(done) de \(TrainerText.kilometersNumber($0)) km" } ?? "\(done) km"
    }

    static func nextLong(_ meters: Double, repeats: Bool) -> String {
        "O próximo longão \(repeats ? "repete os" : "fica em") \(TrainerText.distance(meters))."
    }

    static func unchanged(_ missed: [TrainerWorkout]) -> String {
        let cause = missed.count > 1 ? "desses treinos" : missed.first?.kind == .easy ? "dessa rodagem" : "desse treino"
        return "A próxima semana não muda por causa \(cause)."
    }
}
