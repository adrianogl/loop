import Foundation
import Insights
import LoopCore

enum GamificationText {
    private typealias C = GamificationConstants

    static let weekScoreLabel = "Nota da semana"
    static let execution = "Execução"
    static let volume = "Volume"
    static let strength = "Força"
    static let sleep = "Sono médio"
    static let missing = "—"
    static let achievementsTab = "Conquistas"
    static let emptyBoardTitle = "Sem bloco ativo"
    static let whyLabel = "Por que este"
    static let thisWeekLabel = "Esta semana"
    static let badgeNoticeTitle = "Selo novo"
    static let challengesTitle = "Desafios"
    static let challengesThisWeek = "Esta semana"
    static let challengesPrevious = "Semanas anteriores"
    static let challengesKinds = "Os três desafios"
    static let challengesKindsIntro = "O treinador escolhe um por semana, olhando as últimas 4 semanas. Não pede treino a mais: só os que já estão no plano."
    static let challengesSeeAllLong = "Ver todos os desafios"
    static let challengesNone = "Nenhum desafio esta semana."
    static let challengesHistoryEmpty = "O histórico começa nesta semana. Cada semana com desafio entra aqui quando fecha, no domingo."
    static let challengeDone = "Feito"
    static let challengeMissed = "Não feito"
    static let tickPending = "pendente"
    static let challengeScoreSeparator = "/"

    static func challengeDoneCount(_ challenge: PhaseChallenge) -> Int {
        challenge.ticks.filter { $0.state == .done }.count
    }

    static func challengeScoreNote(_ challenge: PhaseChallenge) -> String {
        let missing = challenge.ticks.count - challengeDoneCount(challenge)
        if missing == 0 { return DSStateTone.good.mark + " " + challengeDone.lowercased() }
        return "faltam \(missing)"
    }

    static func tickValue(_ tick: PhaseChallengeTick) -> String {
        let heartRate = tick.heartRate.map { " \($0)" } ?? ""
        switch tick.state {
        case .done: return DSStateTone.good.mark + heartRate
        case .failed: return DSStateTone.bad.mark + heartRate
        case .pending: return tickPending
        }
    }

    static func challengesHeadline(_ tally: PhaseChallengeTally) -> String {
        "\(tally.done) de \(tally.done + tally.missed) \(doneCaption(tally.done))."
    }

    static func challengesStreak(_ tally: PhaseChallengeTally) -> String {
        tally.streak == 1 ? "1 semana em sequência." : "\(tally.streak) semanas em sequência."
    }

    static func tally(_ tally: PhaseChallengeTally) -> String {
        "\(tally.done) \(doneCaption(tally.done)) · \(tally.missed) \(missedCaption(tally.missed)) · \(tally.streak) \(streakCaption(tally.streak))"
    }

    static func doneCaption(_ count: Int) -> String {
        count == 1 ? "feito" : "feitos"
    }

    static func missedCaption(_ count: Int) -> String {
        count == 1 ? "não feito" : "não feitos"
    }

    static func streakCaption(_ count: Int) -> String {
        count == 1 ? "seguido" : "seguidos"
    }

    static func challengesHeader(phase: TrainerPhase, weekIndex: Int?, weekCount: Int) -> String {
        let name = phaseName(phase)
        let title = name.prefix(1).uppercased() + name.dropFirst()
        return TrainerText.weekProgress(index: weekIndex, total: weekCount).map { "\(title) · \($0)" } ?? title
    }

    static func challengeShortGoal(_ week: PhaseChallengeWeek) -> String {
        let count = week.ticks.count
        switch week.kind {
        case .easyHeartRate: return count == 1 ? "1 rodagem em Z2" : "\(count) rodagens em Z2"
        case .qualityOnTarget: return count == 1 ? "Treino forte com os tiros no alvo" : "\(count) treinos fortes com os tiros no alvo"
        case .longComplete: return "Longão inteiro"
        }
    }

    static func challengeWeekLine(_ week: PhaseChallengeWeek) -> String {
        var parts = [TrainerText.weekTitle(index: week.weekIndex, start: week.weekStart), phaseName(week.phase)]
        if !week.isDone { parts.append("\(week.doneCount) de \(week.ticks.count)") }
        return parts.joined(separator: " · ")
    }

    static func challengeName(_ kind: PhaseChallengeKind) -> String {
        switch kind {
        case .easyHeartRate: "Rodagens em Z2"
        case .qualityOnTarget: "Tiros no alvo"
        case .longComplete: "Longão inteiro"
        }
    }

    static func challengeSummary(_ kind: PhaseChallengeKind) -> String {
        switch kind {
        case .easyHeartRate: "Todas as rodagens da semana com a FC média até o teto da Z2. Entra quando rodagens passaram da Z2."
        case .qualityOnTarget: "Os treinos fortes da semana com todos os tiros dentro do pace prescrito. Entra quando tiros saíram do pace."
        case .longComplete: "Pelo menos 90% do longão, sem pausas além das planejadas. Entra quando longões ficaram curtos ou com pausa."
        }
    }

    static func streakTitle(_ weeks: Int) -> String {
        weeks == 1 ? "1 semana no plano" : "\(weeks) semanas no plano"
    }

    static func streakDetail(record: Int, week: PlanWeekResult?) -> String {
        var parts = ["Recorde: \(record)."]
        if let week {
            let end = WeeklyReportBuilder.weekdayName(week.start.adding(days: 6))
            if !week.canStillCount {
                parts.append("Esta semana saiu do plano; a sequência recomeça na próxima.")
            } else if week.gaps.isEmpty {
                parts.append(week.counts ? "Esta semana já está no plano." : "Esta semana fecha no \(end).")
            } else {
                parts.append("Esta semana fecha no \(end); faltam \(list(week.gaps.map(gap))).")
            }
        }
        return parts.joined(separator: " ")
    }

    static func gap(_ gap: PlanWeekGap) -> String {
        switch gap {
        case .long: "o longão"
        case .quality(let count): count == 1 ? "1 treino forte" : "\(count) treinos fortes"
        case .strength(let count): count == 1 ? "1 força" : "\(count) forças"
        case .kilometers(let km): "\(TodayText.decimal(km, fractionDigits: km < 10 ? 1 : 0)) km"
        }
    }

    static func list(_ items: [String]) -> String {
        guard items.count > 1, let last = items.last else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " e " + last
    }

    static func phaseOf(_ phase: TrainerPhase) -> String {
        switch phase {
        case .general: "da base geral"
        case .base: "da base"
        case .build: "da construção"
        case .specific: "do específico"
        case .taper: "do polimento"
        }
    }

    static func phaseName(_ phase: TrainerPhase) -> String {
        switch phase {
        case .general: "base geral"
        case .base: "base"
        case .build: "construção"
        case .specific: "específico"
        case .taper: "polimento"
        }
    }

    static func challengeTitle(_ phase: TrainerPhase) -> String {
        "Desafio \(phaseOf(phase))"
    }

    static func challengeGoal(_ challenge: PhaseChallenge) -> String {
        let count = challenge.ticks.count
        switch challenge.kind {
        case .easyHeartRate:
            let ceiling = challenge.heartRateCeiling.map { " sem passar de \($0) bpm" } ?? ""
            return (count == 1 ? "1 rodagem em Z2" : "\(count) rodagens em Z2") + ceiling
        case .qualityOnTarget:
            return count == 1 ? "Treino forte com todos os tiros no alvo" : "\(count) treinos fortes com todos os tiros no alvo"
        case .longComplete:
            return "Longão inteiro, sem encurtar nem parar fora do plano"
        }
    }

    static func challengeWhy(_ challenge: PhaseChallenge) -> String {
        let evidence = challenge.evidence
        let fact = switch challenge.kind {
        case .easyHeartRate: "\(evidence.flagged) de \(evidence.total) rodagens passaram da Z2"
        case .qualityOnTarget: "\(evidence.flagged) de \(evidence.total) treinos fortes tiveram tiros fora do pace"
        case .longComplete: "\(evidence.flagged) de \(evidence.total) longões ficaram curtos ou com pausa"
        }
        return "Nas últimas 4 semanas, \(fact). O treinador escolheu este desafio para a fase de \(phaseName(challenge.phase))."
    }

    static func challengeRule(_ kind: PhaseChallengeKind) -> String {
        let rule = switch kind {
        case .easyHeartRate: "Vale a FC média de cada rodagem planejada."
        case .qualityOnTarget: "Vale cada tiro dentro da faixa de pace prescrita."
        case .longComplete: "Vale fechar ao menos 90% do longão sem pausas além das planejadas."
        }
        return rule + " Termina no domingo; não acumula para a semana seguinte. Não pede treino a mais: só os que já estão no plano."
    }

    static func tick(_ tick: PhaseChallengeTick, kind: PhaseChallengeKind) -> String {
        let day = TrainerText.weekdayShort(tick.day)
        guard kind == .easyHeartRate, let heartRate = tick.heartRate else { return day }
        return "\(day) \(heartRate)"
    }

    static func compactLine(_ challenge: PhaseChallenge) -> String {
        let ticks = challenge.ticks.map { tick in
            let mark = switch tick.state {
            case .done: C.tickDoneMark
            case .failed: C.tickFailedMark
            case .pending: ""
            }
            return mark + self.tick(tick, kind: challenge.kind)
        }
        return ([challengeTitle(challenge.phase)] + ticks).joined(separator: C.compactSeparator)
    }

    static func headline(_ week: PlanWeekResult) -> String {
        let value = week.score?.value ?? 0
        let mood = value >= C.greatScore ? "Ótima semana" : value >= C.goodScore ? "Boa semana" : value >= C.fairScore ? "Semana regular" : "Semana abaixo do plano"
        guard let issue = issue(week) else { return mood }
        return "\(mood), \(issue)"
    }

    private static func issue(_ week: PlanWeekResult) -> String? {
        let needed = Int((Double(week.strengthPlanned) * C.strengthShare).rounded(.up))
        if week.longClosed == false { return "longão encurtado" }
        if week.strongMissed > 0 { return "treino forte fora do alvo" }
        if week.isClosed, week.strengthDone < needed { return "força atrasada" }
        if week.isClosed, week.plannedMeters > 0, week.doneMeters < week.plannedMeters * C.volumeShare { return "volume abaixo do plano" }
        return nil
    }

    static func percent(_ value: Int?) -> String {
        value.map { "\($0)%" } ?? missing
    }

    static func strengthCount(_ score: PlanWeekScore) -> String {
        score.strengthPlanned > 0 ? "\(score.strengthDone)/\(score.strengthPlanned)" : missing
    }

    static func sleepAverage(_ seconds: Double?) -> String {
        guard let seconds else { return missing }
        let minutes = Int((seconds / Double(C.secondsPerMinute)).rounded())
        return String(format: "%dh%02d", minutes / C.secondsPerMinute, minutes % C.secondsPerMinute)
    }

    static func boardScore(_ board: PlanBadgeBoard) -> String {
        "\(board.earnedCount) de \(board.badges.count)"
    }

    static func boardScore(plan: PlanBadgeBoard?, history: PlanBadgeBoard?) -> String {
        let boards = [plan, history].compactMap { $0 }
        guard !boards.isEmpty else { return emptyBoardScore }
        return "\(boards.reduce(0) { $0 + $1.earnedCount }) de \(boards.reduce(0) { $0 + $1.badges.count })"
    }

    static func boardCaption(plan: PlanBadgeBoard?) -> String {
        plan.map { "selos ganhos · \($0.earnedCount) neste plano" } ?? "selos ganhos"
    }

    static func recentlyEarned(plan: PlanBadgeBoard?, history: PlanBadgeBoard?) -> [PlanBadge] {
        ((history?.earned ?? []) + (plan?.earned ?? []))
            .sorted { isEarlier($0, $1) }
            .suffix(C.summaryEarnedCount)
    }

    private static func isEarlier(_ first: PlanBadge, _ second: PlanBadge) -> Bool {
        guard let left = first.earned?.day, let right = second.earned?.day else { return false }
        return left < right
    }

    static func historySentence(_ board: PlanBadgeBoard) -> String {
        (board.earnedCount == 1 ? "1 selo" : "\(board.earnedCount) selos") + " no histórico."
    }

    static func historyNext(_ board: PlanBadgeBoard) -> String? {
        board.next.map { "Mais perto: \($0.title.prefix(1).lowercased() + $0.title.dropFirst())." }
    }

    static func tabTitle(_ title: String, board: PlanBadgeBoard?) -> String {
        board.map { "\(title) · \(boardScore($0))" } ?? title
    }

    static func historySection(_ kind: PlanBadgeKind) -> String {
        switch kind {
        case .totalDistance: "Distância total"
        case .runCount: "Corridas"
        case .longRun: "Corridas longas"
        case .totalAscent: "Subida acumulada"
        case .strengthCount: "Força"
        case .runWeeks: "Constância"
        default: ""
        }
    }

    static func historyTotal(_ kind: PlanBadgeKind, _ totals: HistoryBadgeTotals) -> String {
        switch kind {
        case .totalDistance: "\(grouped(totals.kilometers)) km"
        case .runCount: totals.runs == 1 ? "1 corrida" : "\(grouped(totals.runs)) corridas"
        case .longRun: "\(totals.longRuns) de 20 km ou mais"
        case .totalAscent: "\(grouped(totals.ascent)) m"
        case .strengthCount: totals.strength == 1 ? "1 treino" : "\(grouped(totals.strength)) treinos"
        case .runWeeks: (totals.weeks == 1 ? "1 semana seguida" : "\(totals.weeks) semanas seguidas") + " · recorde \(totals.weeksRecord)"
        default: ""
        }
    }

    static func grouped(_ value: Int) -> String {
        TodayText.decimal(Double(value), fractionDigits: 0)
    }

    static func boardSentence(_ board: PlanBadgeBoard) -> String {
        let count = board.earnedCount
        return (count == 1 ? "1 selo" : "\(count) selos") + " no bloco \(board.name)."
    }

    static func boardNext(_ board: PlanBadgeBoard) -> String? {
        board.next.map { "Próximo: \($0.title.prefix(1).lowercased() + $0.title.dropFirst())." }
    }

    static let emptyBoardScore = "0"
    static let emptyBoardDetail = "Crie um plano de corrida para ganhar selos."
    static let challengeThisWeekTitle = "Desafio da semana"
    static let challengesAll = "Todos os desafios"

    static func blockLabel(_ board: PlanBadgeBoard) -> String {
        "Bloco \(board.name) · \(board.earnedCount) de \(board.badges.count)"
    }

    static func shortDate(_ day: Day) -> String {
        day.dayMonth
    }

    static func nextDetail(_ badge: PlanBadge) -> String {
        guard let progress = badge.progress else { return "" }
        let next = progress.nextDay.map { " O próximo é \(WeeklyReportBuilder.weekdayName($0)) \(shortDate($0))." } ?? ""
        switch badge.kind {
        case .long: return (progress.done > 0 ? "Seu maior até agora: \(progress.done) km." : "Nenhum longão ainda.") + next
        case .strength: return "\(progress.done) de \(progress.total) semanas com a força em dia."
        case .planStreak: return "\(progress.done) de \(progress.total) semanas seguidas no plano."
        case .weekScore: return "\(progress.done) de \(progress.total) semanas seguidas."
        default: return progressText(progress) + unit(badge.kind) + "." + next
        }
    }

    static let earnedSection = "Ganhos"
    static let openSection = "Em aberto"
    static let closedSection = "Não dá mais neste plano"
    static let earnedHint = "toque para ver o treino"
    static let nextBadgeTitle = "Próximo selo"
    static let planTab = "Plano"
    static let historyTab = "Histórico"
    static let earnedValue = "ganho"

    static func badgeStatus(_ badge: PlanBadge) -> String {
        if let earned = badge.earned {
            return HistoryBadgeBoard.kinds.contains(badge.kind) ? "\(shortDate(earned.day))/\(earned.day.year)" : shortDate(earned.day)
        }
        return badge.isOpen ? openStatus(badge) : closedStatus(badge)
    }

    private static func openStatus(_ badge: PlanBadge) -> String {
        if let progress = badge.progress {
            return progressText(progress) + (badge.kind == .long ? unit(.long) : "")
        }
        if badge.kind == .weekScore { return badge.bestScore.map { "melhor: \($0)" } ?? missing }
        guard let day = badge.dueDay else { return missing }
        return badge.kind == .lightWeek ? "semana de \(shortDate(day))" : shortDate(day)
    }

    private static func closedStatus(_ badge: PlanBadge) -> String {
        switch badge.kind {
        case .long: badge.progress.map { "\($0.done) de \($0.total) km" } ?? missing
        case .strength: badge.progress.map { "\($0.done) de \($0.total)" } ?? missing
        case .threshold, .vo2max: "fora do alvo"
        case .lightWeek: "fora do plano"
        case .goal: "prova encerrada"
        case .planStreak: badge.progress.map(progressText) ?? missing
        case .weekScore: badge.progress.map(progressText) ?? badge.bestScore.map { "melhor: \($0)" } ?? missing
        case .planDone: "não concluído"
        case .record, .totalDistance, .runCount, .longRun, .totalAscent, .strengthCount, .runWeeks: missing
        }
    }

    private static func progressText(_ progress: PlanBadgeProgress) -> String {
        "\(grouped(progress.done)) de \(grouped(progress.total))"
    }

    private static func unit(_ kind: PlanBadgeKind) -> String {
        switch kind {
        case .long, .totalDistance: " km"
        case .totalAscent: " m"
        case .strengthCount: " treinos"
        case .runCount: " corridas"
        case .runWeeks: " semanas seguidas"
        default: ""
        }
    }

    static func challengeDay(_ tick: PhaseChallengeTick, count: Int) -> String {
        let name = count <= C.fullWeekdayLimit ? WeeklyReportBuilder.weekdayName(tick.day) : TrainerText.weekdayShort(tick.day)
        return switch tick.state {
        case .done: C.tickDoneMark + name
        case .failed: C.tickFailedMark + name
        case .pending: name
        }
    }

    static func challengeDayLabel(_ tick: PhaseChallengeTick) -> String {
        let state = switch tick.state {
        case .done: challengeDone.lowercased()
        case .failed: challengeMissed.lowercased()
        case .pending: tickPending
        }
        return "\(WeeklyReportBuilder.weekdayName(tick.day)), \(state)"
    }

    static func badgeNotice(_ badge: PlanBadgeEarned, streak: Int) -> String {
        streak > 0 ? "\(badge.title). \(streakTitle(streak).prefix(1).uppercased() + streakTitle(streak).dropFirst())." : "\(badge.title)."
    }
}
