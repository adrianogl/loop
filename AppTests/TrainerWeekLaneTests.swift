import Foundation
import Insights
import LoopCore
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct TrainerWeekLaneTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let monday = Day(iso: "2026-12-21")!
    private static let today = monday.adding(days: 1)

    private static func row(_ offset: Int, _ kind: TrainerDayKind, _ meters: Double, status: TrainerDayStatus = .planned, estimate: RunTimeRange? = nil, isChanged: Bool = false, steps: [TrainerStep] = [], strength: String? = nil) -> TrainerDayRow {
        let workout = TrainerWorkout(day: monday.adding(days: offset), kind: kind, title: "", totalMeters: meters, steps: steps, rationale: "")
        return TrainerDayRow(workout: workout, status: status, run: nil, isChanged: isChanged, strength: strength.map { [TrainerStrengthLine(id: UUID(), name: $0, isDone: false)] } ?? [], estimate: estimate)
    }

    private static func done(kilometers: Double, seconds: Double, score: Int? = nil) -> WorkoutRowData {
        WorkoutRowData(
            activityId: 1, title: "Corrida", names: [], dayIso: monday.iso, dateText: "", distanceText: nil, durationText: nil, paceText: nil,
            hasPrescription: true, score: score, kilometers: kilometers, zoneShares: [], weekStart: monday, movingSeconds: seconds
        )
    }

    private static let scores: [Int?] = [4, 7, nil, 3, 6, 3, 6]
    private static var difficulty: TrainerWeekDifficulty {
        let days = scores.enumerated().map { offset, score in
            TrainerWeekDifficultyDay(
                day: monday.adding(days: offset), state: score == nil ? .rest : offset == 0 ? .done : .upcoming, kind: nil, score: score,
                intensity: nil, isToday: offset == 1,
                plannedScore: offset == 0 ? 3 : score, doneScore: offset == 0 ? score : nil
            )
        }
        return TrainerWeekDifficulty(score: 7, plannedScore: 7, average: 6, days: days)
    }

    private static var week: [(TrainerDayRow, [WorkoutRowData])] {
        let easy = RunTimeRange(fastest: 2_950, slowest: 3_110)
        let progressive = [TrainerStep(kind: .steady, meters: 14_000), TrainerStep(kind: .work, meters: 6_000, method: .goalPace)]
        return [
            (row(0, .easy, 11_000, status: .done, strength: "Superiores"), [done(kilometers: 11.3, seconds: 3_420)]),
            (row(1, .threshold, 12_000, status: .today, estimate: RunTimeRange(fastest: 3_490, slowest: 3_590), isChanged: true), []),
            (row(2, .off, 0), []),
            (row(3, .easy, 10_000, estimate: easy, strength: "Pernas"), []),
            (row(4, .vo2max, 9_600, estimate: RunTimeRange(fastest: 3_010, slowest: 3_170)), []),
            (row(5, .easy, 10_000, estimate: easy), []),
            (row(6, .long, 20_000, estimate: RunTimeRange(fastest: 5_830, slowest: 6_050), steps: progressive), []),
        ]
    }

    private static var rows: [TrainerWeekPaneRow] {
        TrainerWeekPaneText.rows(TrainerWeekEntries.entries(rows: week.map(\.0), done: week.flatMap(\.1)), selected: nil, today: today, difficulty: difficulty)
    }

    private static var lanes: [TrainerWeekLaneData] {
        rows.compactMap { row in
            guard case .workout(let lane) = row.content else { return nil }
            return lane
        }
    }

    private static var block: TrainerWeekLoadData {
        TrainerWeekLoadText.block(difficulty: difficulty, doneKilometers: 11.3, plannedKilometers: 72.6, showsAverage: true)
    }

    @Test func blockShowsLoadVolumeAndAverage() {
        #expect(Self.block == TrainerWeekLoadData(score: 7, average: 6, planned: 7, kilometers: "11,3", plannedKilometers: "72,6"))
        #expect(TrainerWeekLoadText.average(6) == "média das últimas 8 semanas: 6")
    }

    @Test func blockHidesTheAverageOfAPastWeek() {
        #expect(TrainerWeekLoadText.block(difficulty: Self.difficulty, doneKilometers: 11.3, plannedKilometers: 72.6, showsAverage: false).average == nil)
    }

    @Test func blockWithoutPlanShowsOnlyTheVolume() {
        let block = TrainerWeekLoadText.block(difficulty: nil, doneKilometers: 8, plannedKilometers: nil, showsAverage: true)
        #expect(block == TrainerWeekLoadData(kilometers: "8,0"))
        #expect(TrainerWeekLoadText.volumeSuffix(block) == " km")
    }

    @Test func markerSitsBetweenSegments() {
        let width: CGFloat = 347
        #expect(TrainerWeekLoadText.markerCenter(average: 6, width: width) == 208.5)
        #expect(TrainerWeekLoadText.markerCenter(average: 10, width: width) == 345.5)
    }

    @Test func plannedLaneShowsEstimateAndLoad() {
        let lane = Self.lanes[1]
        #expect(lane.isToday)
        #expect(lane.load == .planned(7))
        #expect(lane.meters == 12_000)
        #expect(lane.detail == TrainerWeekLaneDetail(text: "58 min–1h00"))
    }

    @Test func onlyTheLaneAfterTodayHidesItsTopLine() {
        #expect(Self.lanes.map(\.hidesTopLine) == [false, false, true, false, false, false, false])
    }

    @Test func doneLaneShowsRealDistanceAndTime() {
        let lane = Self.lanes[0]
        #expect(lane.meters.map { Int($0.rounded()) } == 11_300)
        #expect(lane.detail == TrainerWeekLaneDetail(text: "57 min"))
        #expect(lane.load == .done(planned: 3, done: 4))
    }

    @Test func laneTakesTheZoneOfTheMainWork() {
        #expect(Self.lanes.map(\.zone) == [2, 4, nil, 2, 5, 2, 3])
    }

    @Test func restLaneHasNoDistanceTimeOrLoad() {
        let lane = Self.lanes[2]
        #expect(lane.load == nil)
        #expect(lane.meters == nil)
        #expect(lane.detail == nil)
        #expect(lane.isRest)
    }

    @Test func missedLaneIsDimAndKeepsThePlannedDistance() {
        let day = TrainerWeekDifficultyDay(day: Self.monday, state: .missed, kind: .easy, score: nil, intensity: nil, isToday: false, plannedScore: 3)
        let week = TrainerWeekDifficulty(score: 1, plannedScore: 1, average: nil, days: [day])
        let lane = TrainerWeekBoardText.lane(Self.row(0, .easy, 10_000, status: .missed), runs: [], today: Self.today, difficulty: week)
        #expect(lane.meters == 10_000)
        #expect(lane.isDistancePending)
        #expect(lane.detail == TrainerWeekLaneDetail(text: "não feito"))
        #expect(lane.mark == nil)
        #expect(lane.load == .missed(3))
        #expect(!lane.isRest)
    }

    @Test func doneLaneShowsTheScoreAndTheCheck() {
        let lane = TrainerWeekBoardText.lane(
            Self.row(0, .easy, 10_000, status: .done), runs: [Self.done(kilometers: 10, seconds: 3_000, score: 95)], today: Self.today, difficulty: nil
        )
        #expect(lane.detail == TrainerWeekLaneDetail(text: "nota 95"))
        #expect(lane.mark == "✓")
    }

    @Test func attentionStatesHaveNoExclamationMark() {
        for status in [TrainerDayStatus.partial, .offTarget, .missed, .skipped] {
            let detail = TrainerWeekBoardText.detail(Self.row(0, .easy, 10_000, status: status), runs: [])
            #expect(detail?.text.contains("!") == false)
        }
    }

    @Test func runWithoutHeartRateShowsOnlyThePlannedLoad() {
        let day = TrainerWeekDifficultyDay(day: Self.monday, state: .done, kind: .easy, score: 3, intensity: .light, isToday: false, plannedScore: 3)
        let week = TrainerWeekDifficulty(score: 1, plannedScore: 1, average: nil, days: [day])
        let lane = TrainerWeekBoardText.lane(Self.row(0, .easy, 10_000, status: .done), runs: [], today: Self.today, difficulty: week)
        #expect(lane.load == .done(planned: 3, done: nil))
    }

    @Test func runOutsideThePlanMarksTodayAndHasNoLoad() {
        let run = Self.done(kilometers: 8, seconds: 2_400)
        let lane = TrainerWeekBoardText.extraLane(run, today: Self.monday)
        #expect(lane.isToday)
        #expect(lane.load == nil)
        #expect(lane.detail == TrainerWeekLaneDetail(text: "40 min"))
        #expect(!TrainerWeekBoardText.extraLane(run, today: Self.today).isToday)
    }

    @Test func rendersTheWeek() throws {
        for (scheme, suffix) in [(ColorScheme.dark, "escuro"), (.light, "claro")] {
            for width in [390.0, 820.0] {
                var plan = TrainerStoreTests.plan()
                plan.target = TrainerTarget(kind: .paceDistance, name: "4:00/km até 21 km", distanceMeters: 21_000, goalPace: 240)
                plan.paces.threshold = 248
                let content = VStack(alignment: .leading, spacing: DSSpacing.s4) {
                    TrainerGoalCard(plan: plan)
                    DSAnswerHeadline(primary: TrainerPlanPageText.weekHeadline(index: 6), secondary: TrainerPlanPageText.weekSubheadline(Self.monday))
                    VStack(alignment: .leading, spacing: 0) {
                        TrainerWeekLoadBlock(data: Self.block)
                        DSLaneGroup { ForEach(Self.rows) { row in
                                switch row.content {
                                case .workout(let data): TrainerWeekLane(data: data)
                                case .strength(let data): TrainerWeekStrengthLane(data: data)
                                }
                            } }
                    }
                }
                .padding(BrandConstants.screenPadding)
                .frame(width: width)
                .background(BrandColors.background)
                .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: content)
                renderer.scale = 2
                let image = try #require(renderer.uiImage)
                if let output = Self.output, FileManager.default.fileExists(atPath: output.path()), let data = image.pngData() {
                    try data.write(to: output.appending(path: "semana-\(Int(width))-\(suffix).png"))
                }
            }
        }
    }
}
