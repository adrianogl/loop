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

    static func release(_ anchor: WeeklyPublishAnchor, today: Day, minutes: Int) -> String {
        let day = anchor.day == today ? C.today : WeeklyPublishText.onAnchorDay(anchor.day.isoWeekday).lowercased()
        guard anchor.day >= today else { return String(format: C.releaseFormat, C.today) }
        guard anchor.isRun else { return String(format: C.releaseTimeFormat, day, WeeklyPublishText.time(minutes)) }
        return String(format: C.releaseRunFormat, day, anchor.isLong ? C.long : C.run)
    }

    static func title(_ notice: TrainerNextWeekNotice) -> String {
        String(format: C.weekFormat, notice.index)
    }

    static func detail(_ notice: TrainerNextWeekNotice) -> String {
        TrainerPlanPageText.capitalized(notice.release)
    }

    static func calendar(_ notice: TrainerNextWeekNotice) -> String {
        String(format: C.calendarFormat, notice.index, notice.release)
    }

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
