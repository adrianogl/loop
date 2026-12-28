import Foundation
import Insights
import LoopCore

enum WeekClosingText {
    private typealias C = WeekClosingConstants
    private typealias V = TrainerVisibleWeekConstants

    static let scoreTitle = "Nota da semana"
    static let runs = "Corridas"
    static let quality = "Fortes no alvo"
    static let strength = "Força"
    static let runSection = "Corrida"
    static let extraSection = "Também na semana"
    static let analysis = "Análise"
    static let planned = "Planejado"
    static let done = "Feito"
    static let notDone = "não feito"
    static let upcoming = "a fazer"
    static let rest = "Folga"
    static let noPlan = "fora do plano"
    static let extraRun = "Corrida"
    static let scoreLabel = "nota"
    static let openTitle = "Ver o fechamento completo"
    static let openDetail = "Corridas, força e a semana que começa"
    static let reasonPrefix = "Por que mudou: "
    static let watchRemoved = "A semana anterior saiu da Garmin."
    static let nextWeek = "Semana seguinte"
    static let sending = "Enviando a semana nova ao relógio e o e-mail."
    static let sendingWorkouts = "Enviando os treinos ao relógio."
    static let watchPending = "Falta enviar a semana nova ao relógio."
    static let emailPending = "Falta enviar o e-mail da semana."
    static let joiner = " · "
    static let period = "."

    static func status(_ state: ClosedWeekSendState) -> WeekClosingStatus? {
        switch state {
        case .none: nil
        case .sending: WeekClosingStatus(text: sending, isPending: false)
        case .sendingWorkouts: WeekClosingStatus(text: sendingWorkouts, isPending: false)
        case .watchPending: WeekClosingStatus(text: watchPending, isPending: true)
        case .emailPending: WeekClosingStatus(text: emailPending, isPending: true)
        }
    }

    static func headline(_ closing: WeekClosing) -> String {
        title(closing.number) + period
    }

    static func title(_ number: Int?) -> String {
        number.map { String(format: V.closedFormat, $0) } ?? V.closedFallback
    }

    static func volume(_ closing: WeekClosing) -> String {
        let closed = closing.payload.closed
        let done = WeeklyPublishText.km(closed.doneKm)
        return closed.plannedKm.map { String(format: V.volumeFormat, done, WeeklyPublishText.km($0)) } ?? String(format: V.volumeOnlyFormat, done)
    }

    static func scoreHeadline(_ score: WeeklyEmailWeekScore) -> String {
        [scoreTitle, score.headline].map { $0.hasSuffix(period) ? $0 : $0 + period }.joined(separator: " ")
    }

    static func scoreParts(_ score: WeeklyEmailWeekScore) -> String {
        [
            score.execution.map { "execução \($0)" }, score.volume.map { "volume \($0)%" },
            score.strength.map { "força \($0.done)/\($0.planned)" },
            score.sleepMinutes.map { "sono médio " + GamificationText.sleepAverage(Double($0) * WeeklyPublishConstants.secondsPerMinute) },
        ].compactMap { $0 }.joined(separator: joiner)
    }

    static func scoreHistory(_ score: WeeklyEmailWeekScore) -> String? {
        score.history.count < 2 ? nil : "últimas semanas: " + score.history.map(String.init).joined(separator: joiner)
    }

    static func percent(_ closed: WeeklyEmailClosed) -> String? {
        closed.percent.flatMap { closed.weekScore?.volume == $0 ? nil : "\($0)% do planejado" }
    }

    static func numbers(_ closed: WeeklyEmailClosed) -> [WeekClosingNumber] {
        let due = closed.strengthDays.filter { !$0.upcoming }.count
        return [
            WeekClosingNumber(title: runs, value: "\(closed.runs)", suffix: closed.plannedRuns.map(of) ?? ""),
            closed.quality.map { WeekClosingNumber(title: quality, value: "\($0.done)", suffix: of($0.planned)) },
            due > 0 ? WeekClosingNumber(title: strength, value: "\(closed.strength)", suffix: of(due)) : nil,
        ].compactMap { $0 }
    }

    static func load(_ closing: WeekClosing) -> TrainerWeekLoadData {
        let closed = closing.payload.closed
        return TrainerWeekLoadData(
            score: closing.load, planned: closing.plannedLoad, kilometers: WeeklyPublishText.km(closed.doneKm), plannedKilometers: closed.plannedKm.map(WeeklyPublishText.km)
        )
    }

    static func title(_ item: WeeklyEmailClosedDay, run: WorkoutRowData?) -> String {
        if item.status == .off { return rest }
        guard let planned = item.planned else { return run?.title ?? extraRun }
        return planned.title.replacingOccurrences(of: C.distancePattern, with: "", options: .regularExpression)
    }

    static func planned(_ item: WeeklyEmailClosedDay, kilometers: Double?) -> String {
        guard let planned = item.planned else { return noPlan }
        let total = kilometers.map { WeeklyPublishText.km($0) + " km" }
        guard let detail = planned.detail else { return total ?? planned.title }
        guard let total else { return detail }
        let startsWithPace = detail.components(separatedBy: joiner).first?.contains(WrittenViewConstants.perKilometer) == true
        return total + (startsWithPace ? joiner : ", com ") + detail
    }

    static func done(_ item: WeeklyEmailClosedDay, isPast: Bool) -> String {
        guard let done = item.done else { return item.status == .upcoming && !isPast ? upcoming : notDone }
        return [done.title, done.detail].compactMap { $0 }.joined(separator: joiner)
    }

    static func unbroken(_ text: String) -> String {
        text.unbrokenPace.replacingOccurrences(of: C.rangeDash, with: C.unbrokenRangeDash)
    }

    static func note(_ row: TrainerDayRow, runs: [WorkoutRowData]) -> String? {
        let detail = row.status == .missed || row.status == .partial || runs.contains { $0.score != nil } ? nil : TrainerWeekBoardText.detail(row, runs: runs)?.text
        let mark = TrainerWeekBoardText.mark(row).flatMap { $0 == TrainerWeekBoardText.doneMark ? nil : $0 }
        let parts = [detail, mark].compactMap { $0 }
        return parts.isEmpty || row.workout.kind == .off ? nil : parts.joined(separator: joiner)
    }

    static func strengthDone(_ item: WeeklyEmailStrengthDay, isUpcoming: Bool) -> String {
        item.done.map { TrainerWeekBoardText.doneMark + " " + $0 } ?? (isUpcoming ? upcoming : notDone)
    }

    static func analysis(_ sections: [WeeklyEmailSection], partial: TrainerCyclePartial?) -> [WeeklyEmailSection] {
        guard let partial else { return sections }
        let text = TrainerCyclePartialText.emailText(partial)
        return sections.compactMap { section in
            guard section.title == TrainerCyclePartialText.title, section.text.hasPrefix(text) else { return section }
            let rest = section.text.dropFirst(text.count).trimmingCharacters(in: .whitespacesAndNewlines)
            guard let colon = rest.range(of: ": ") else { return rest.isEmpty ? nil : WeeklyEmailSection(title: section.title, text: rest) }
            return WeeklyEmailSection(title: String(rest[..<colon.lowerBound]), text: String(rest[colon.upperBound...]))
        }
    }

    static func hasNext(_ closing: WeekClosing) -> Bool {
        let next = closing.payload.next
        return next.totalKm != nil || !next.runs.isEmpty || !next.strength.isEmpty
    }

    static func nextTitle(_ closing: WeekClosing, start: Day) -> String {
        WeeklyPublishText.weekTitle(index: closing.nextNumber, first: start)
    }

    static func weekTitle(_ number: Int?, start: Day) -> String {
        TrainerText.weekTitle(index: number, start: start)
    }

    static func nextSummary(_ next: WeeklyEmailNext) -> String? {
        let runs = next.runs.count
        let parts = [next.totalKm.map { WeeklyPublishText.km($0) + " km" }, runs == 0 ? nil : runs == 1 ? "1 corrida" : "\(runs) corridas"].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ") + period
    }

    static func phase(_ next: WeeklyEmailNext) -> String? {
        next.phase.map(TrainerPlanPageText.capitalized)
    }

    static func nextRuns(_ title: String) -> String {
        "\(runSection) da \(title.lowercased())"
    }

    static func nextStrength(_ title: String) -> String {
        "\(strength) da \(title.lowercased())"
    }

    static func run(_ run: WeeklyEmailRun) -> String {
        run.weekday.lowercased() + joiner + run.title
    }

    static func session(_ session: WeeklyEmailSession) -> String {
        [session.weekday.lowercased(), session.title, session.minutes.map { "\($0) min" }, session.source].compactMap { $0 }.joined(separator: joiner)
    }

    static func watch(_ watch: WeeklyEmailWatch) -> String {
        "No relógio: " + (watch.count == 1 ? "1 treino" : "\(watch.count) treinos")
    }

    static func watchDetail(_ watch: WeeklyEmailWatch) -> String {
        let days = Set([watch.from, watch.to]).sorted().compactMap(Day.init(iso:)).map { "\(TrainerText.weekdayShort($0)) \($0.day)/\($0.month)" }
        return "\(watch.runs) \(watch.runs == 1 ? "corrida" : "corridas") e \(watch.strength) de força, \(days.joined(separator: " a ")). \(watchRemoved)"
    }

    static func cardDetail(_ closing: WeekClosing) -> String {
        let closed = closing.payload.closed
        let runs = closed.days.filter { $0.planned != nil }
        let workouts = (done: runs.filter { $0.done != nil }.count + closed.strengthDays.filter { $0.done != nil }.count, planned: runs.count + closed.strengthDays.count)
        return [
            volume(closing), workouts.planned > 0 ? String(format: V.workoutsFormat, workouts.done, workouts.planned) : nil,
            closing.longClosed.map { $0 ? "longão feito" : "longão não fechou" }, closed.weekScore.map { "\(scoreLabel) \($0.score)" },
        ].compactMap { $0 }.joined(separator: joiner)
    }

    private static func of(_ count: Int) -> String {
        " de \(count)"
    }
}
