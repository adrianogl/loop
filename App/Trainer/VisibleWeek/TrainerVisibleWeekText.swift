import Foundation
import Insights
import LoopCore

enum TrainerVisibleWeekText {
    private typealias C = TrainerVisibleWeekConstants

    static let hiddenDay = "Este treino aparece quando a semana dele sair."
    static let hiddenTomorrow = "A próxima semana ainda não saiu."
    static let hiddenWeek = "Esta semana ainda não saiu."
    static let hiddenRequest = "Nenhum treino desta semana muda. Ao aplicar, as próximas semanas já saem com o ajuste."
    static let hiddenRows = "O ajuste também vale para as próximas semanas, que aparecem quando cada uma sair."
    static let hiddenChanges = "As mudanças das próximas semanas aparecem quando cada uma sair."
    static let chatRule = "A próxima semana ainda não saiu para o atleta. Não descreva nem estime os treinos dela; diga que ela sai depois do fechamento desta."

    static func title(_ week: TrainerClosedWeek) -> String {
        week.index.map { String(format: C.closedFormat, $0) } ?? C.closedFallback
    }

    static func detail(_ week: TrainerClosedWeek) -> String {
        let done = TrainerText.kilometersNumber(week.doneMeters)
        let volume = week.plannedMeters.map { String(format: C.volumeFormat, done, TrainerText.kilometersNumber($0)) }
            ?? String(format: C.volumeOnlyFormat, done)
        let workouts = String(format: C.workoutsFormat, week.doneWorkouts, week.plannedWorkouts)
        let long = week.longClosed.map { $0 ? TrainerWeeksConstants.longClosed : TrainerWeeksConstants.longOpen }
        return [volume, workouts, long].compactMap { $0 }.joined(separator: C.separator)
    }
}
