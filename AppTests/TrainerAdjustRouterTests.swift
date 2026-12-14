import Foundation
import Insights
import Testing
import TrainingCore
@testable import loop

@Suite struct TrainerAdjustRouterTests {
    private static let today = Day(year: 2026, month: 11, day: 30)

    private static func workout(_ offset: Int, kind: TrainerDayKind = .easy, meters: Double = 8_000) -> TrainerWorkout {
        TrainerWorkout(day: today.adding(days: offset), kind: kind, title: "Treino", totalMeters: meters, steps: [], paceLow: 310, paceHigh: 330, rationale: "")
    }

    private static func plan(_ workouts: [TrainerWorkout], versions: [TrainerVersion] = []) -> TrainerPlan {
        TrainerPlan(
            target: TrainerTarget(kind: .race, name: "Meia", date: today.adding(days: 60), distanceMeters: 21_097, goalSeconds: 5_700),
            structure: [:],
            paces: TrainerPaces(easy: 320, long: 315, threshold: 260, vo2max: 240, thresholdSource: .work, vo2Source: .prediction),
            weeks: [TrainerWeek(index: 6, start: today, phase: .build, isRecovery: false, plannedMeters: 50_000, longMeters: 20_000, thresholdFocus: "", vo2Focus: "")],
            workouts: workouts,
            versions: versions,
            strength: []
        )
    }

    private static let weekPlan = plan((0..<7).map { workout($0, kind: $0 == 5 ? .long : .easy) })

    @Test func chipsRouteToTheirFlows() {
        let day = Self.today.adding(days: 3)
        let route = { (chip: TrainerAdjustChip) in
            TrainerAdjustRouter.flow(for: chip, selectedDay: day, focusDay: day, today: Self.today)
        }

        #expect(route(.swapDay) == .editDay(day))
        #expect(route(.littleTime) == .editDay(day))
        #expect(route(.lighterWeek) == .lightWeek(Self.today))
        #expect(route(.postponeLong) == .postponeLong(Self.today))
        #expect(route(.pain) == .request(.pain))
        #expect(route(.paces) == .planForm)
        #expect(route(.goal) == .planForm)
    }

    @Test func dayChipsWithoutDayShowNotice() {
        #expect(TrainerAdjustRouter.flow(for: .swapDay, selectedDay: nil, focusDay: nil, today: Self.today) == .noDay)
        #expect(TrainerAdjustRouter.flow(for: .lighterWeek, selectedDay: nil, focusDay: nil, today: Self.today.adding(days: 2)) == .lightWeek(Self.today))
    }

    @Test func dayCellsCoverTheWeekAndMarkWhatCanChange() {
        let wednesday = Self.today.adding(days: 2)
        let workouts = [Self.workout(0), Self.workout(2, kind: .vo2max), Self.workout(5, kind: .long, meters: 18_000)]
        let cells = TrainerAdjustRouter.dayCells(workouts: workouts, adjustable: [wednesday, Self.today.adding(days: 5)], done: [Self.today], today: wednesday)

        #expect(cells.count == 7)
        #expect(cells.first?.day == Self.today)
        #expect(cells[0].isDone && !cells[0].isSelectable && cells[0].detail == "feito")
        #expect(cells[1].title == TrainerText.restTitle && !cells[1].isSelectable)
        #expect(cells[2].isToday && cells[2].isSelectable && cells[2].weekday.hasSuffix("· hoje"))
        #expect(cells[5].detail == "18 km")
    }

    @Test func dayCellsReachTheLastAdjustableDay() {
        let nextTuesday = Self.today.adding(days: 8)
        let cells = TrainerAdjustRouter.dayCells(workouts: [], adjustable: [nextTuesday], done: [], today: Self.today)

        #expect(cells.last?.day == nextTuesday)
        #expect(cells.last?.isSelectable == true)
    }

    @Test func preselectsRequestedDayOrNextAdjustable() {
        let adjustable = [2, 3, 5].map { Self.today.adding(days: $0) }

        #expect(TrainerAdjustRouter.preselectedDay(requested: adjustable[1], adjustable: adjustable, today: Self.today) == adjustable[1])
        #expect(TrainerAdjustRouter.preselectedDay(requested: nil, adjustable: adjustable, today: Self.today) == adjustable[0])
        #expect(TrainerAdjustRouter.preselectedDay(requested: Self.today.adding(days: 4), adjustable: adjustable, today: Self.today) == nil)
        #expect(TrainerAdjustRouter.preselectedDay(requested: Self.today.adding(days: 7), adjustable: adjustable, today: Self.today) == nil)
    }

    @Test func requestStartsOnChosenDayButNeverBeforeToday() {
        #expect(TrainerAdjustRouter.requestFrom(selectedDay: Self.today.adding(days: 2), today: Self.today) == Self.today.adding(days: 2))
        #expect(TrainerAdjustRouter.requestFrom(selectedDay: Self.today.adding(days: -2), today: Self.today) == Self.today)
        #expect(TrainerAdjustRouter.requestFrom(selectedDay: nil, today: Self.today) == Self.today)
    }

    @Test func requestChangeDetectsSwapCategoryAndChip() {
        let submit = { (text: String, chip: TrainerAdjustChip?) in
            TrainerAdjustRouter.submit(text: text, chip: chip, intent: .change, plan: Self.weekPlan, today: Self.today)
        }

        #expect(submit("Posso trocar sábado e domingo", nil) == .swap(TrainerChatSwap(first: Self.today.adding(days: 5), second: Self.today.adding(days: 6))))
        #expect(submit("Viajo quinta, só consigo correr sexta cedo", nil) == .request(.travel))
        #expect(submit("Estou muito cansado", nil) == .request(.fatigue))
        #expect(submit("Quero mudar tudo", nil) == .request(.other))
        #expect(submit("Joelho", .pain) == .request(.pain))
    }

    @Test func requestChangeWithQuestionMarkStaysARequest() {
        let submit = TrainerAdjustRouter.submit(text: "Por que o limiar está assim?", chip: nil, intent: .change, plan: Self.weekPlan, today: Self.today)

        #expect(submit == .request(.other))
    }

    @Test func askAlwaysOpensTheChat() {
        let ask = { (text: String, chip: TrainerAdjustChip?) in
            TrainerAdjustRouter.submit(text: text, chip: chip, intent: .ask, plan: Self.weekPlan, today: Self.today)
        }

        #expect(ask("Por que a meta de limiar subiu?", nil) == .chat("Por que a meta de limiar subiu?"))
        #expect(ask("Vou viajar quinta", nil) == .chat("Vou viajar quinta"))
        #expect(ask("Posso trocar sábado e domingo", nil) == .chat("Posso trocar sábado e domingo"))
        #expect(ask("  ", nil) == .chat(""))
        #expect(ask("Joelho", .pain) == .chat("Joelho"))
    }

    @Test func rowsListOnlyChangedDaysFromToday() {
        let before = [Self.workout(-1), Self.workout(0), Self.workout(3), Self.workout(4, kind: .long, meters: 20_000)]
        var shorter = Self.workout(3)
        shorter.totalMeters = 6_000
        let after = [Self.workout(-1, meters: 5_000), Self.workout(0), shorter, Self.workout(4, kind: .off)]

        let rows = TrainerAdjustRouter.rows(before: before, after: after, from: Self.today)

        #expect(rows.map(\.day) == [Self.today.adding(days: 3), Self.today.adding(days: 4)])
        #expect(rows[0].label == "Qui 3")
        #expect(rows[0].before.title.contains("8 km"))
        #expect(rows[0].after.title.contains("6 km"))
        #expect(rows[1].after.title == TrainerText.restTitle)
    }

    @Test func proposalUsesNewVersionSummaryScopeAndLimit() {
        let before = Self.plan((0..<20).map { Self.workout($0) })
        let version = TrainerVersion(number: 1, createdAt: .now, trigger: .lightWeek(Self.today), summary: "Semana mais leve.", changes: [])
        let after = Self.plan((0..<20).map { Self.workout($0, meters: 6_000) }, versions: [version])

        let proposal = TrainerAdjustRouter.proposal(action: .lightWeek(Self.today), before: before, after: after, today: Self.today, fallback: "x")

        #expect(proposal.summary == "Semana mais leve.")
        #expect(proposal.rows.count == TrainerAdjustConstants.rowLimit)
        #expect(proposal.hiddenRows == 20 - TrainerAdjustConstants.rowLimit)
        #expect(proposal.scope == "até 19 dez")
    }

    @Test func recloseProposalShowsEveryDayWithItsReason() {
        let before = Self.plan((0..<12).map { Self.workout($0) })
        let reasoned = Self.today.adding(days: 2)
        let change = TrainerChange(kind: .changed, day: reasoned, title: "Rodagem", reason: "A semana segura o volume.")
        let version = TrainerVersion(number: 1, createdAt: .now, trigger: .weekEnded(5), summary: "Fechamento da semana 5 refeito.", changes: [change])
        let after = Self.plan((0..<12).map { Self.workout($0, meters: 6_000) }, versions: [version])

        let proposal = TrainerAdjustRouter.proposal(
            action: .reclose(5), before: before, after: after, today: Self.today, fallback: "x", choosesDays: true
        )

        #expect(proposal.choosesDays)
        #expect(proposal.rows.count == 12)
        #expect(proposal.hiddenRows == 0)
        #expect(proposal.summary == "Fechamento da semana 5 refeito. \(TrainerAdjustText.chooseDays)")
        #expect(proposal.rows.first { $0.day == reasoned }?.reason == "A semana segura o volume.")
        #expect(proposal.rows.first { $0.day == Self.today }?.reason == nil)
        #expect(TrainerAdjustText.applyCount(2, of: 3) == "Aplicar 2 de 3")
    }

    @Test func proposalWithoutChangesSaysSoAndThisWeekScope() {
        let unchanged = TrainerAdjustRouter.proposal(action: .lightWeek(Self.today), before: Self.weekPlan, after: Self.weekPlan, today: Self.today, fallback: "x")
        #expect(unchanged.summary == TrainerAdjustText.noChange)
        #expect(unchanged.scope == nil)

        var workouts = Self.weekPlan.workouts
        workouts[2].totalMeters = 5_000
        let changed = TrainerAdjustRouter.proposal(action: .lightWeek(Self.today), before: Self.weekPlan, after: Self.plan(workouts), today: Self.today, fallback: "Fallback")
        #expect(changed.summary == "Fallback")
        #expect(changed.scope == TrainerAdjustText.thisWeek)
    }

    @Test func chipHintsTheCategory() {
        #expect(TrainerAdjustRouter.category(text: "Tenho mais tempo livre essa semana", chip: .littleTime) == .other)
        #expect(TrainerAdjustRouter.category(text: "Vou viajar", chip: .pain) == .pain)
        #expect(TrainerAdjustRouter.category(text: "Quero algo mais tranquilo", chip: .lighterWeek) == .fatigue)
        #expect(TrainerAdjustRouter.category(text: "Vou viajar", chip: .lighterWeek) == .travel)
        #expect(TrainerAdjustRouter.category(text: "Tenho mais tempo livre", chip: nil) == .moreTime)
        #expect(TrainerAdjustRouter.submit(text: "Sem tempo nenhum", chip: .littleTime, intent: .change, plan: Self.weekPlan, today: Self.today) == .request(.other))
    }

    @Test func requestTrimsTextAndKeepsUntilAfterFrom() {
        let request = TrainerAdjustRouter.request(category: .travel, text: " Viagem ", from: Self.today.adding(days: 2), until: Self.today)

        #expect(request.text == "Viagem")
        #expect(request.until == Self.today.adding(days: 2))
        #expect(request == TrainerAdjustRouter.request(category: .travel, text: "Viagem", from: Self.today.adding(days: 2), until: Self.today))
    }
}
