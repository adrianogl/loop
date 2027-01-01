import Foundation
import Testing
@testable import Metrics

private func near(_ values: [Double], _ expected: [Double], tolerance: Double = 0.01) -> Bool {
    values.count == expected.count && zip(values, expected).allSatisfy { abs($0 - $1) < tolerance }
}

private func expectCovers(_ route: CourseRoute, _ workoutMeters: Double) {
    #expect(abs(route.legs.reduce(0) { $0 + $1.meters } - workoutMeters) < 0.01)
    var cursor = 0.0
    for leg in route.legs {
        #expect(abs(leg.startMeters - cursor) < 0.01)
        #expect(leg.meters > 0)
        cursor += leg.meters
    }
}

@Suite struct CourseRouteTests {
    @Test func shortOutAndBackTurnsAtHalf() {
        let route = CourseRoute.plan(kind: .outAndBack, courseMeters: 5_000, workoutMeters: 8_000)

        #expect(near(route.turns, [4_000]))
        #expect(abs(route.reach - 4_000) < 0.01)
        #expect(route.finishGap == 0)
        #expect(route.legs.map(\.role) == [.out, .back])
        expectCovers(route, 8_000)
    }

    @Test func longOutAndBackAddsAShortOne() {
        let route = CourseRoute.plan(kind: .outAndBack, courseMeters: 5_000, workoutMeters: 12_000)

        #expect(near(route.turns, [5_000, 11_000]))
        #expect(route.legs.map(\.role) == [.out, .back, .out, .back])
        #expect(abs(route.reach - 5_000) < 0.01)
        #expect(route.finishGap == 0)
        expectCovers(route, 12_000)
    }

    @Test func measuredExcessIsCutAtTheTurn() {
        let route = CourseRoute.plan(kind: .outAndBack, courseMeters: 5_040, workoutMeters: 10_000)

        #expect(near(route.turns, [5_000]))
        #expect(route.legs.count == 2)
        expectCovers(route, 10_000)
    }

    @Test func smallShortageOverrunsTheStart() {
        let route = CourseRoute.plan(kind: .outAndBack, courseMeters: 4_985, workoutMeters: 10_000)

        #expect(near(route.turns, [4_985]))
        #expect(route.legs.count == 2)
        #expect(abs(route.legs[1].meters - 5_015) < 0.01)
        #expect(route.legs[1].from == 4_985)
        #expect(route.legs[1].to == 0)
        #expect(route.finishGap == 0)
        expectCovers(route, 10_000)
    }

    @Test func shortageBeyondTheOverrunAddsAShortOutAndBack() {
        let route = CourseRoute.plan(kind: .outAndBack, courseMeters: 4_900, workoutMeters: 10_000)

        #expect(near(route.turns, [4_900, 9_900]))
        #expect(route.legs.count == 4)
        expectCovers(route, 10_000)
    }

    @Test func shortLoopWorkoutTurnsBack() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 18_206, workoutMeters: 8_000)

        #expect(near(route.turns, [4_000]))
        #expect(route.legs.map(\.role) == [.out, .back])
        #expect(route.finishGap == 0)
        expectCovers(route, 8_000)
    }

    @Test func nearLoopKeepsTheLap() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 18_206, workoutMeters: 18_000)

        #expect(route.turns.isEmpty)
        #expect(route.legs.map(\.role) == [.lap])
        #expect(abs(route.finishGap - 206) < 0.01)
        #expect(abs(route.reach - 18_000) < 0.01)
        expectCovers(route, 18_000)
    }

    @Test func loopMissingMoreThanTheNearLapTurnsBack() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 18_206, workoutMeters: 17_700)

        #expect(near(route.turns, [8_850]))
        #expect(route.finishGap == 0)
        expectCovers(route, 17_700)
    }

    @Test func loopPlusExtra() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 18_206, workoutMeters: 20_000)

        #expect(route.legs.count == 3)
        #expect(route.legs.map(\.role) == [.lap, .out, .back])
        #expect(near(route.turns, [19_103]))
        #expect(route.finishGap == 0)
        #expect(abs(route.reach - 18_206) < 0.01)
        expectCovers(route, 20_000)
    }

    @Test func loopLeftoverOverrunsTheStart() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 9_950, workoutMeters: 10_000)

        #expect(route.legs.map(\.role) == [.lap])
        #expect(route.turns.isEmpty)
        #expect(route.legs[0].to == 9_950)
        #expect(abs(route.legs[0].meters - 10_000) < 0.01)
        #expect(route.finishGap == 0)
        #expect(route.positions(of: 9_980).isEmpty)
        expectCovers(route, 10_000)
    }

    @Test func leftoverWithoutAFullLapIsCutNormally() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 5_000, workoutMeters: 80)

        #expect(route.legs.map(\.role) == [.out, .back])
        #expect(near(route.turns, [40]))
        expectCovers(route, 80)
    }

    @Test func trackLapsNeverTurn() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 400, workoutMeters: 10_000)

        #expect(route.legs.count == 25)
        #expect(route.legs.allSatisfy { $0.role == .lap })
        #expect(route.turns.isEmpty)
        #expect(route.finishGap == 0)
        expectCovers(route, 10_000)
    }

    @Test func fractionalLapLengthDoesNotCreateAnExtraLap() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 0.1, workoutMeters: 0.3)

        #expect(route.legs.count == 3)
        #expect(route.legs.allSatisfy { $0.role == .lap })
        #expect(route.finishGap == 0)
    }

    @Test func marksRepeatOnTheWayBack() {
        let route = CourseRoute.plan(kind: .outAndBack, courseMeters: 5_000, workoutMeters: 8_000)

        #expect(near(route.positions(of: 2_100), [2_100, 5_900]))
    }

    @Test func marksBeyondTheTurnAreGone() {
        let route = CourseRoute.plan(kind: .outAndBack, courseMeters: 5_000, workoutMeters: 8_000)

        #expect(route.positions(of: 4_500).isEmpty)
    }

    @Test func markAtTheTurnAppearsOnce() {
        let route = CourseRoute.plan(kind: .outAndBack, courseMeters: 5_000, workoutMeters: 8_000)

        #expect(near(route.positions(of: 4_000), [4_000]))
    }

    @Test func markJustBeyondTheTurnStillCountsOnce() {
        for route in [
            CourseRoute.plan(kind: .outAndBack, courseMeters: 5_000, workoutMeters: 8_000),
            CourseRoute.plan(kind: .loop, courseMeters: 7_600, workoutMeters: 8_000),
        ] {
            let turn = route.turns.last ?? 0
            let atTheTurn = route.legs.last { $0.role == .out }?.to ?? 0

            #expect(near(route.positions(of: atTheTurn).filter { abs($0 - turn) < 5 }, [turn]))
            #expect(near(route.positions(of: atTheTurn + 0.5).filter { abs($0 - turn) < 5 }, [turn]))
            #expect(route.positions(of: atTheTurn + 5).allSatisfy { abs($0 - turn) > 5 })
        }
        let short = CourseRoute.plan(kind: .outAndBack, courseMeters: 5_000, workoutMeters: 8_000)
        #expect(near(short.positions(of: 4_000.5), [4_000]))
        #expect(short.positions(of: 4_005).isEmpty)
    }

    @Test func marksRepeatOnEveryLap() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 400, workoutMeters: 1_200)

        #expect(near(route.positions(of: 150), [150, 550, 950]))
        #expect(near(route.positions(of: 0), [0, 400, 800, 1_200]))
    }

    @Test func invalidInputGivesAnEmptyRoute() {
        let inputs: [(Double, Double)] = [
            (0, 8_000), (5_000, 0), (-5_000, 8_000), (5_000, -1), (.nan, 8_000), (5_000, .infinity),
        ]
        for (course, workout) in inputs {
            for kind in CourseKind.allCases {
                let route = CourseRoute.plan(kind: kind, courseMeters: course, workoutMeters: workout)
                #expect(route.legs.isEmpty)
                #expect(route.turns.isEmpty)
                #expect(route.reach == 0)
                #expect(route.finishGap == 0)
                #expect(route.positions(of: 100).isEmpty)
            }
        }
    }

    @Test func absurdLapCountGivesAnEmptyRoute() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 1e-300, workoutMeters: 1e300)

        #expect(route.legs.isEmpty)
        #expect(route.finishGap == 0)
    }

    @Test func roundsDown() {
        #expect(CourseRounding.nominalMeters(9_970) == 10_000)
        #expect(CourseRounding.nominalMeters(9_800) == 9_500)
        #expect(CourseRounding.nominalMeters(10_300) == 10_000)
        #expect(CourseRounding.nominalMeters(10_600) == 10_500)
        #expect(CourseRounding.nominalMeters(18_206) == 18_000)
        #expect(CourseRounding.nominalMeters(400) == 400)
    }

    @Test func leftoverOfExactlyTheOverrunDoesNotTurn() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 9_900, workoutMeters: 10_000)

        #expect(route.legs.map(\.role) == [.lap])
        #expect(route.turns.isEmpty)
        #expect(route.legs[0].to == 9_900)
        #expect(abs(route.legs[0].meters - 10_000) < 0.01)
        #expect(route.finishGap == 0)
        expectCovers(route, 10_000)
    }

    @Test func loopMissingExactlyTheNearLapKeepsTheLap() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 18_206, workoutMeters: 17_706)

        #expect(route.legs.map(\.role) == [.lap])
        #expect(route.turns.isEmpty)
        #expect(abs(route.finishGap - 500) < 0.01)
        expectCovers(route, 17_706)
    }

    @Test func fullOutAndBackTurnsAtTheEnd() {
        let route = CourseRoute.plan(kind: .outAndBack, courseMeters: 5_000, workoutMeters: 10_000)

        #expect(route.legs.map(\.role) == [.out, .back])
        #expect(near(route.turns, [5_000]))
        #expect(route.finishGap == 0)
        expectCovers(route, 10_000)
    }

    @Test func markAtTheStartAppearsAtTheStartAndAtTheFinish() {
        let route = CourseRoute.plan(kind: .outAndBack, courseMeters: 5_000, workoutMeters: 8_000)

        #expect(near(route.positions(of: 0), [0, 8_000]))
    }

    @Test(arguments: [0.0, 0.4, 399.6, 400])
    func startOfALoopIsAlsoTheEndOfEachLap(mark: Double) {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 400, workoutMeters: 1_200)

        #expect(near(route.positions(of: mark), [0, 400, 800, 1_200], tolerance: 0.7))
    }

    @Test func unfinishedLapDoesNotReachTheStartAgain() {
        let one = CourseRoute.plan(kind: .loop, courseMeters: 8_200, workoutMeters: 8_000)
        let two = CourseRoute.plan(kind: .loop, courseMeters: 8_200, workoutMeters: 16_000)

        #expect(near(one.positions(of: 0), [0]))
        #expect(near(one.positions(of: 8_200), [0]))
        #expect(near(two.positions(of: 8_200), [0, 8_200]))
        #expect(one.positions(of: 8_100).isEmpty)
    }

    @Test func startMarkOfALoopWithAnExtraStretchHasNoDuplicates() {
        let route = CourseRoute.plan(kind: .loop, courseMeters: 18_206, workoutMeters: 20_000)

        #expect(near(route.positions(of: 0), [0, 18_206, 20_000]))
        #expect(near(route.positions(of: 18_206), [0, 18_206, 20_000]))
    }

    @Test func endOfAnOutAndBackIsNotTheStart() {
        let route = CourseRoute.plan(kind: .outAndBack, courseMeters: 5_000, workoutMeters: 10_000)

        #expect(near(route.positions(of: 5_000), [5_000]))
    }

    @Test func pointToPointShorterThanTheCourseTurnsAtHalf() {
        let route = CourseRoute.plan(kind: .pointToPoint, courseMeters: 10_000, workoutMeters: 8_000)

        #expect(route.legs.map(\.role) == [.out, .back])
        #expect(near(route.legs.map(\.from), [0, 4_000]))
        #expect(near(route.legs.map(\.to), [4_000, 0]))
        #expect(near(route.turns, [4_000]))
        #expect(route.finishGap == 0)
        #expect(abs(route.reach - 4_000) < 0.01)
        expectCovers(route, 8_000)
        #expect(route == CourseRoute.plan(kind: .outAndBack, courseMeters: 10_000, workoutMeters: 8_000))
    }

    @Test func pointToPointAlmostTheSizeOfTheCourseStopsBeforeTheFinish() {
        let route = CourseRoute.plan(kind: .pointToPoint, courseMeters: 10_000, workoutMeters: 9_700)

        #expect(route.legs.map(\.role) == [.out])
        #expect(route.legs[0].from == 0)
        #expect(abs(route.legs[0].to - 9_700) < 0.01)
        #expect(route.turns.isEmpty)
        #expect(abs(route.finishGap - 300) < 0.01)
        #expect(abs(route.reach - 9_700) < 0.01)
        expectCovers(route, 9_700)
    }

    @Test func pointToPointStopsOnTheWayOnlyWithinTheNearLapLimit() {
        let atTheLimit = CourseRoute.plan(kind: .pointToPoint, courseMeters: 10_000, workoutMeters: 9_500)
        #expect(atTheLimit.legs.map(\.role) == [.out])
        #expect(abs(atTheLimit.finishGap - 500) < 0.01)

        let beyond = CourseRoute.plan(kind: .pointToPoint, courseMeters: 10_000, workoutMeters: 9_400)
        #expect(beyond.legs.map(\.role) == [.out, .back])
        #expect(near(beyond.turns, [4_700]))
        #expect(beyond.finishGap == 0)
        expectCovers(beyond, 9_400)
    }

    @Test func pointToPointOfTheSameSizeIsOnlyTheWay() {
        let route = CourseRoute.plan(kind: .pointToPoint, courseMeters: 10_000, workoutMeters: 10_000)

        #expect(route.legs.map(\.role) == [.out])
        #expect(route.turns.isEmpty)
        #expect(route.finishGap == 0)
        expectCovers(route, 10_000)
    }

    @Test func pointToPointLongerThanTheCourseTurnsAtHalfAndEndsAtTheStart() {
        let route = CourseRoute.plan(kind: .pointToPoint, courseMeters: 10_000, workoutMeters: 12_000)

        #expect(route.legs.map(\.role) == [.out, .back])
        #expect(near(route.turns, [6_000]))
        #expect(near(route.legs.map(\.to), [6_000, 0]))
        #expect(route.finishGap == 0)
        expectCovers(route, 12_000)
    }

    @Test func pointToPointOfTwiceTheCourseEndsAtTheStart() {
        let route = CourseRoute.plan(kind: .pointToPoint, courseMeters: 10_000, workoutMeters: 20_000)

        #expect(route.legs.map(\.role) == [.out, .back])
        #expect(route.legs[1].to == 0)
        #expect(near(route.turns, [10_000]))
        expectCovers(route, 20_000)
    }

    @Test func pointToPointBeyondTwiceTheCoursePlansLikeAnOutAndBack() {
        let route = CourseRoute.plan(kind: .pointToPoint, courseMeters: 4_000, workoutMeters: 13_000)

        #expect(route.legs.map(\.role) == [.out, .back, .out, .back])
        #expect(near(route.legs.map(\.from), [0, 4_000, 0, 2_500]))
        #expect(near(route.legs.map(\.to), [4_000, 0, 2_500, 0]))
        #expect(near(route.turns, [4_000, 10_500]))
        expectCovers(route, 13_000)
        #expect(route == CourseRoute.plan(kind: .outAndBack, courseMeters: 4_000, workoutMeters: 13_000))

        let ahead = CourseRoute.plan(kind: .pointToPoint, courseMeters: 4_000, workoutMeters: 9_000)
        #expect(ahead.legs.map(\.role) == [.out, .back, .out, .back])
        #expect(near(ahead.legs.map(\.to), [4_000, 0, 500, 0]))
        #expect(near(ahead.turns, [4_000, 8_500]))
        expectCovers(ahead, 9_000)
    }

    @Test func pointToPointSmallExcessPassesTheFinishWithoutTurning() {
        let route = CourseRoute.plan(kind: .pointToPoint, courseMeters: 9_950, workoutMeters: 10_000)

        #expect(route.legs.count == 1)
        #expect(route.legs[0].to == 9_950)
        #expect(abs(route.legs[0].meters - 10_000) < 0.01)
        #expect(route.turns.isEmpty)
        #expect(route.finishGap == 0)
        expectCovers(route, 10_000)

        let back = CourseRoute.plan(kind: .pointToPoint, courseMeters: 5_000, workoutMeters: 10_080)
        #expect(back.legs.map(\.role) == [.out, .back])
        #expect(abs(back.legs[1].meters - 5_080) < 0.01)
        #expect(near(back.turns, [5_000]))
        expectCovers(back, 10_080)
    }

    @Test func pointToPointExcessBeyondTheOverrunTurnsAtHalf() {
        let route = CourseRoute.plan(kind: .pointToPoint, courseMeters: 9_800, workoutMeters: 10_000)

        #expect(route.legs.map(\.role) == [.out, .back])
        #expect(near(route.turns, [5_000]))
        #expect(route.legs[1].to == 0)
        expectCovers(route, 10_000)
    }

    @Test func pointToPointSmallShortageStopsBeforeTheFinish() {
        let route = CourseRoute.plan(kind: .pointToPoint, courseMeters: 10_040, workoutMeters: 10_000)

        #expect(route.legs.count == 1)
        #expect(abs(route.finishGap - 40) < 0.01)
        #expect(route.turns.isEmpty)
    }

    @Test func pointToPointMarksFollowTheDirectionOfEachPass() {
        let route = CourseRoute.plan(kind: .pointToPoint, courseMeters: 10_000, workoutMeters: 12_000)

        #expect(near(route.positions(of: 5_000), [5_000, 7_000]))
        #expect(near(route.positions(of: 0), [0, 12_000]))
        #expect(route.positions(of: 9_000).isEmpty)
        #expect(route.positions(of: 10_000).isEmpty)

        let long = CourseRoute.plan(kind: .pointToPoint, courseMeters: 10_000, workoutMeters: 24_000)
        #expect(near(long.positions(of: 9_000), [9_000, 11_000]))
        #expect(near(long.positions(of: 1_000), [1_000, 19_000, 21_000, 23_000]))

        let short = CourseRoute.plan(kind: .pointToPoint, courseMeters: 10_000, workoutMeters: 9_700)
        #expect(near(short.positions(of: 9_000), [9_000]))
        #expect(short.positions(of: 9_900).isEmpty)
    }

    @Test func turnsOfTheOtherKindsAreUnchanged() {
        #expect(near(CourseRoute.plan(kind: .loop, courseMeters: 18_206, workoutMeters: 8_000).turns, [4_000]))
        #expect(near(CourseRoute.plan(kind: .outAndBack, courseMeters: 5_000, workoutMeters: 12_000).turns, [5_000, 11_000]))
        #expect(CourseRoute.plan(kind: .loop, courseMeters: 5_000, workoutMeters: 10_000).turns.isEmpty)
    }

    @Test func courseKindKeepsItsStoredNames() throws {
        #expect(CourseKind.loop.rawValue == "loop")
        #expect(CourseKind.outAndBack.rawValue == "outAndBack")
        #expect(CourseKind.pointToPoint.rawValue == "pointToPoint")
    }

    @Test func roundingStartsAtTheStepMinusTheSlack() {
        #expect(CourseRounding.nominalMeters(450) == 500)
        #expect(CourseRounding.nominalMeters(449) == 449)
    }
}
