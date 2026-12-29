import FITReader
import Foundation
import GarminAPI
import Metrics
import Testing
@testable import loop

@MainActor
@Suite(.timeLimit(.minutes(1))) struct CourseEditorModelTests {
    private let square = [EditorPlane.point(0, 0), EditorPlane.point(1_000, 0), EditorPlane.point(1_000, 1_000)]

    private func model(_ router: FakeCourseRouter, elevation: FakeCourseElevation? = nil) -> CourseEditorModel {
        CourseEditorModel(router: router, start: nil, elevating: elevation, elevationDelay: .zero)
    }

    private func draw(_ points: [Coordinate], on model: CourseEditorModel) async {
        for point in points { await model.tap(point) }
    }

    private func coordinates(_ model: CourseEditorModel) -> [Coordinate] {
        model.path.map { Coordinate(lat: $0.latitude, lon: $0.longitude) }
    }

    private func elevatedDistances(_ model: CourseEditorModel) -> [Double]? {
        guard case .ready(let points) = model.elevation else { return nil }
        return points.map(\.distance)
    }

    private func largestRepeat(_ model: CourseEditorModel) -> Int {
        zip(model.path, model.path.dropFirst()).filter { $1.distance - $0.distance < 0.01 }.count
    }

    @Test func loopClosesByItself() async {
        let model = model(FakeCourseRouter())

        await draw(square, on: model)

        #expect(coordinates(model).last == square[0])
        #expect(abs(model.measuredMeters - (2_000 + 1_000 * 2.0.squareRoot())) < 1)
        #expect(model.canContinue)
    }

    @Test func outAndBackShowsTheTotal() async {
        let model = model(FakeCourseRouter())
        model.kind = .outAndBack

        await draw([EditorPlane.point(0, 0), EditorPlane.point(5_040, 0)], on: model)

        #expect(abs(model.measuredMeters - 10_080) < 1)
        #expect(model.nominalMeters == 10_000)
        #expect(model.canContinue)
    }

    @Test func pointToPointCountsOnlyTheDrawnWayAndDoesNotClose() async {
        let router = FakeCourseRouter()
        let model = model(router)
        model.kind = .pointToPoint

        await draw([EditorPlane.point(0, 0), EditorPlane.point(5_040, 0)], on: model)

        #expect(abs(model.measuredMeters - 5_040) < 1)
        #expect(model.nominalMeters == 5_000)
        #expect(model.canContinue)
        #expect(router.calls.count == 1)
        #expect(coordinates(model).count == 2)
    }

    @Test func changingALoopToPointToPointDropsTheClosingStretch() async {
        let model = model(FakeCourseRouter())
        await draw(square, on: model)
        #expect(coordinates(model) == square + [square[0]])

        model.kind = .pointToPoint
        await model.settle()

        #expect(coordinates(model) == square)
        #expect(model.canContinue)
    }

    @Test func continueNeedsEnoughTaps() async {
        let model = model(FakeCourseRouter())
        #expect(!model.canContinue)

        await draw(Array(square.prefix(2)), on: model)
        #expect(!model.canContinue)

        model.kind = .outAndBack
        await model.settle()
        #expect(model.canContinue)
    }

    @Test func undoRemovesOneTap() async {
        let router = FakeCourseRouter()
        let model = model(router)
        await draw(Array(square.prefix(2)), on: model)
        let before = model.path

        await model.tap(square[2])
        let calls = router.calls.count
        model.undo()

        #expect(model.path == before)
        #expect(!model.isRouting)
        #expect(router.calls.count == calls)
    }

    @Test func undoEverythingLeavesAnEmptyDrawing() async {
        let model = model(FakeCourseRouter())
        await draw(square, on: model)

        for _ in square { model.undo() }

        #expect(model.path.isEmpty)
        #expect(!model.canUndo)
        #expect(model.measuredMeters == 0)
        model.undo()
        #expect(model.path.isEmpty)
    }

    @Test func failedRouteBecomesAStraightLine() async {
        let corner = square[1]
        let end = square[2]
        let router = FakeCourseRouter { from, to in
            if from == corner, to == end { throw CourseRouterError.noRoute }
            return [from, EditorPlane.point(500, -100), to]
        }
        let model = model(router)
        await draw(Array(square.prefix(2)), on: model)
        let firstLeg = Array(coordinates(model).prefix(3))

        await model.tap(end)

        #expect(Array(coordinates(model).prefix(4)) == firstLeg + [end])
        #expect(model.straightLegs == 1)
        #expect(model.lastLegIsStraight)
        #expect(model.canContinue)
    }

    @Test func failedClosingLegIsAlsoAStraightLine() async {
        let start = square[0]
        let router = FakeCourseRouter { from, to in
            if to == start { throw CourseRouterError.noRoute }
            return [from, to]
        }
        let model = model(router)

        await draw(square, on: model)

        #expect(coordinates(model) == square + [start])
        #expect(model.straightLegs == 1)
        model.kind = .outAndBack
        #expect(model.straightLegs == 0)
    }

    @Test func freehandSkipsTheRouter() async {
        let router = FakeCourseRouter()
        let model = model(router)
        model.isFreehand = true

        await draw(square, on: model)

        #expect(router.calls.isEmpty)
        #expect(coordinates(model) == square + [square[0]])
        #expect(model.straightLegs == 0)
    }

    @Test func freehandLegDoesNotChangeTheOnesAlreadyRouted() async {
        let router = FakeCourseRouter { [$0, EditorPlane.point(500, -100), $1] }
        let model = model(router)
        model.kind = .outAndBack
        await draw(Array(square.prefix(2)), on: model)
        let routed = coordinates(model)

        model.isFreehand = true
        await model.tap(square[2])

        #expect(coordinates(model) == routed + [square[2]])
        #expect(router.calls.count == 1)
    }

    @Test func lateAnswerAfterUndoIsIgnored() async {
        let router = FakeCourseRouter()
        let model = model(router)
        await draw(Array(square.prefix(2)), on: model)
        let before = model.path
        router.heldCalls = [2]
        let pending = Task { await model.tap(square[2]) }
        await router.waitForCall(2)
        #expect(model.isRouting)
        #expect(!model.canContinue)
        #expect(model.pendingPoints == [square[2]])

        model.undo()
        #expect(model.path == before)
        #expect(!model.isRouting)

        router.release(2)
        await pending.value
        await model.settle()

        #expect(model.path == before)
        #expect(model.pendingPoints.isEmpty)
    }

    @Test func newTapDoesNotWaitForTheUndoneRoute() async {
        let router = FakeCourseRouter()
        let model = model(router)
        await model.tap(square[0])
        router.heldCalls = [0, 1]
        let undone = Task { await model.tap(square[1]) }
        await router.waitForCall(0)
        model.undo()
        let current = Task { await model.tap(square[2]) }
        await router.waitForCall(1)

        router.release(0)
        await EditorWait.until { router.answered.contains(0) }
        await EditorWait.forPendingWork()

        #expect(model.isRouting)
        #expect(coordinates(model) == [square[0]])
        #expect(model.pendingPoints == [square[2]])

        router.release(1)
        await undone.value
        await current.value
        #expect(coordinates(model) == [square[0], square[2], square[0]])
        #expect(!model.isRouting)
    }

    @Test func tapsWhileRoutingAreQueued() async {
        let router = FakeCourseRouter()
        let model = model(router)
        await model.tap(square[0])
        router.heldCalls = [0]
        let first = Task { await model.tap(square[1]) }
        await router.waitForCall(0)
        let second = Task { await model.tap(square[2]) }
        await EditorWait.until { model.pendingPoints.count == 2 }
        #expect(router.calls.count == 1)

        router.release(0)
        await first.value
        await second.value

        #expect(coordinates(model) == square + [square[0]])
        #expect(router.calls.count == 3)
    }

    @Test func undoOfAQueuedTapKeepsTheRouteInProgress() async {
        let router = FakeCourseRouter()
        let model = model(router)
        model.kind = .outAndBack
        await model.tap(square[0])
        router.heldCalls = [0]
        let first = Task { await model.tap(square[1]) }
        await router.waitForCall(0)
        let second = Task { await model.tap(square[2]) }
        await EditorWait.until { model.pendingPoints.count == 2 }

        model.undo()
        router.release(0)
        await first.value
        await second.value

        #expect(coordinates(model) == Array(square.prefix(2)))
        #expect(router.calls.count == 1)
    }

    @Test func undoRecomputesAClosingLegThatNeverArrived() async {
        let router = FakeCourseRouter()
        let model = model(router)
        await model.tap(square[0])
        router.heldCalls = [1]
        let first = Task { await model.tap(square[1]) }
        await router.waitForCall(1)
        await model.tap(square[2])
        router.release(1)
        await first.value

        model.undo()
        await model.settle()

        #expect(coordinates(model) == [square[0], square[1], square[0]])
    }

    @Test func switchingKindKeepsTheTaps() async {
        let model = model(FakeCourseRouter())
        await draw(square, on: model)
        let loop = model.path

        model.kind = .outAndBack
        #expect(coordinates(model) == square)
        #expect(!model.isRouting)

        model.kind = .loop
        await model.settle()
        #expect(model.path == loop)
    }

    @Test func switchingToLoopComputesTheClosingLeg() async {
        let router = FakeCourseRouter()
        let model = model(router)
        model.kind = .outAndBack
        await draw(square, on: model)
        #expect(router.calls.count == 2)

        model.kind = .loop
        await model.settle()

        #expect(router.calls.count == 3)
        #expect(coordinates(model) == square + [square[0]])
    }

    @Test func switchingToOutAndBackCancelsTheClosingLeg() async {
        let router = FakeCourseRouter()
        let model = model(router)
        await model.tap(square[0])
        router.heldCalls = [1]
        let pending = Task { await model.tap(square[1]) }
        await router.waitForCall(1)

        model.kind = .outAndBack
        #expect(!model.isRouting)
        router.release(1)
        await pending.value

        #expect(coordinates(model) == Array(square.prefix(2)))
    }

    @Test func startMovesToTheStreet() async {
        let street = EditorPlane.point(0, 40)
        let router = FakeCourseRouter { from, to in [from == EditorPlane.point(0, 0) ? street : from, to] }
        let model = model(router)

        await draw(square, on: model)

        #expect(coordinates(model).first == street)
        #expect(coordinates(model).last == street)
        #expect(router.calls.last?.to == street)
    }

    @Test func legsStartExactlyWhereThePreviousOneEnded() async {
        let router = FakeCourseRouter { from, to in
            [Coordinate(lat: from.lat + 0.00003, lon: from.lon), Coordinate(lat: to.lat + 0.0004, lon: to.lon)]
        }
        let model = model(router)

        await draw(square, on: model)

        let points = coordinates(model)
        #expect(points.first == points.last)
        #expect(largestRepeat(model) == 0)
        #expect(router.calls[2].from == points[1])
        #expect(points.count == 5)
    }

    @Test func farStartOfARouteIsJoinedByAShortLine() async {
        let tapped = square[1]
        let detour = EditorPlane.point(1_060, 0)
        let router = FakeCourseRouter { from, to in [from == tapped ? detour : from, to] }
        let model = model(router)
        model.kind = .outAndBack

        await draw(square, on: model)

        #expect(coordinates(model) == [square[0], tapped, detour, square[2]])
    }

    @Test(arguments: [(90.0, 0), (110, 1)])
    func longJoinCountsAsAStraightLeg(gap: Double, straightLegs: Int) async {
        let tapped = square[1]
        let router = FakeCourseRouter { from, to in [from == tapped ? EditorPlane.point(1_000 + gap, 0) : from, to] }
        let model = model(router)
        model.kind = .outAndBack

        await draw(square, on: model)

        #expect(model.straightLegs == straightLegs)
        #expect(model.lastLegIsStraight == (straightLegs == 1))
        #expect(coordinates(model).count == 4)
    }

    @Test func longJoinToTheStartCountsAsAStraightLeg() async {
        let start = square[0]
        let router = FakeCourseRouter { from, to in [from, to == start ? EditorPlane.point(0, 150) : to] }
        let model = model(router)

        await draw(square, on: model)

        #expect(model.straightLegs == 1)
        #expect(coordinates(model).last == start)
    }

    @Test func tapOnTheEndOfTheRouteIsIgnored() async {
        let street = EditorPlane.point(1_000, 60)
        let tapped = square[1]
        let router = FakeCourseRouter { from, to in [from, to == tapped ? street : to] }
        let model = model(router)
        model.kind = .outAndBack
        await draw(Array(square.prefix(2)), on: model)

        await model.tap(EditorPlane.point(1_001, 60))

        #expect(router.calls.count == 1)
        model.undo()
        #expect(coordinates(model) == [square[0]])
    }

    @Test func routeWithoutLengthBecomesAStraightLine() async {
        let model = model(FakeCourseRouter { from, _ in [from, from] })
        model.kind = .outAndBack

        await draw(Array(square.prefix(2)), on: model)

        #expect(coordinates(model) == Array(square.prefix(2)))
        #expect(model.straightLegs == 1)
    }

    @Test func tapOnTheStartClosesWithoutAnotherRoute() async {
        let router = FakeCourseRouter()
        let model = model(router)
        await draw(square, on: model)
        let calls = router.calls.count

        await model.tap(square[0])

        #expect(coordinates(model) == square + [square[0]])
        #expect(router.calls.count == calls + 1)
        #expect(largestRepeat(model) == 0)
    }

    @Test func repeatedTapIsIgnored() async {
        let model = model(FakeCourseRouter())
        await draw(Array(square.prefix(2)) + [square[1]], on: model)

        model.undo()

        #expect(coordinates(model) == [square[0]])
    }

    @Test func climbOfALoopIsTheLapOne() async {
        let elevation = FakeCourseElevation { $0.distance <= 1_000 ? $0.distance / 50 : 0 }
        elevation.heldCalls = Set(0..<square.count)
        let model = model(FakeCourseRouter(), elevation: elevation)

        await draw(square, on: model)
        await EditorWait.until { elevation.requests.last == model.path }
        #expect(model.elevation == .loading)
        #expect(model.profile == nil)
        elevation.requests.indices.forEach(elevation.release)
        await model.settleElevation()

        #expect(abs((model.profile?.gain ?? 0) - 20) < 0.1)
        #expect(model.profile?.turns.isEmpty == true)
    }

    @Test func climbOfAnOutAndBackCountsBothWays() async {
        let altitudes = [0.0, 30, 10]
        let elevation = FakeCourseElevation { altitudes[min(Int(($0.distance / 1_000).rounded()), 2)] }
        let model = model(FakeCourseRouter(), elevation: elevation)
        model.kind = .outAndBack

        await draw(square, on: model)
        await model.settleElevation()

        #expect(abs((model.profile?.gain ?? 0) - 50) < 0.1)
        #expect(abs((model.profile?.points.last?.meters ?? 0) - 4_000) < 1)
        #expect(abs((model.profile?.meters ?? 0) - 4_000) < 1)
        #expect(model.profile?.turns.count == 1)
    }

    @Test func lateElevationOfAnOlderPathIsIgnored() async {
        let elevation = FakeCourseElevation { _ in 7 }
        elevation.heldCalls = [0]
        let model = model(FakeCourseRouter(), elevation: elevation)
        model.kind = .outAndBack
        await draw(Array(square.prefix(2)), on: model)
        await elevation.waitForCall(0)
        await model.tap(square[2])
        await model.settleElevation()
        #expect(elevatedDistances(model) == model.path.map(\.distance))

        elevation.release(0)
        await EditorWait.until { elevation.answered.contains(0) }
        await EditorWait.forPendingWork()

        #expect(model.path.count == 3)
        #expect(elevatedDistances(model) == model.path.map(\.distance))
    }

    @Test func waitingForTheElevationFollowsAnEdit() async {
        let elevation = FakeCourseElevation()
        elevation.heldCalls = [0, 1]
        let model = model(FakeCourseRouter(), elevation: elevation)
        model.kind = .outAndBack
        await draw(Array(square.prefix(2)), on: model)
        await elevation.waitForCall(0)
        let distances = Task {
            await model.settleElevation()
            return elevatedDistances(model)
        }
        await EditorWait.forPendingWork()
        await model.tap(square[2])
        await elevation.waitForCall(1)
        elevation.release(0)
        await EditorWait.forPendingWork()
        elevation.release(1)

        #expect(await distances.value == model.path.map(\.distance))
        #expect(model.path.count == 3)
    }

    @Test func missingElevationIsRequestedAgain() async {
        let elevation = FakeCourseElevation(altitude: nil)
        let model = model(FakeCourseRouter(), elevation: elevation)
        await draw(square, on: model)
        await model.settleElevation()
        #expect(model.elevation == .unavailable)
        let requests = elevation.requests.count

        elevation.altitude = { _ in 7 }
        model.continueToMarks()
        #expect(model.elevation == .loading)
        await model.settleElevation()

        #expect(elevatedDistances(model) == model.path.map(\.distance))
        #expect(elevation.requests.count == requests + 1)
        model.retryElevation()
        await model.settleElevation()
        #expect(elevation.requests.count == requests + 1)
    }

    @Test func stoppingCancelsQueuedRoutes() async {
        let router = FakeCourseRouter()
        let model = model(router)
        await model.tap(square[0])
        router.heldCalls = [0]
        let first = Task { await model.tap(square[1]) }
        await router.waitForCall(0)
        let second = Task { await model.tap(square[2]) }
        await EditorWait.until { model.pendingPoints.count == 2 }

        model.stop()
        #expect(!model.isRouting)
        router.release(0)
        await first.value
        await second.value

        #expect(router.calls.count == 1)
        #expect(coordinates(model) == [square[0]])
    }

    @Test func stoppingCancelsTheElevation() async {
        let elevation = FakeCourseElevation()
        elevation.heldCalls = [0]
        let model = model(FakeCourseRouter(), elevation: elevation)
        model.kind = .outAndBack
        await draw(Array(square.prefix(2)), on: model)
        await elevation.waitForCall(0)

        model.stop()
        elevation.release(0)
        await model.settleElevation()

        #expect(model.elevation == .loading)
        #expect(model.profile == nil)
    }

    @Test func missingElevationIsNotAZeroClimb() async {
        let model = model(FakeCourseRouter(), elevation: FakeCourseElevation(altitude: nil))
        model.kind = .outAndBack

        await draw(square, on: model)
        await model.settleElevation()

        #expect(model.elevation == .unavailable)
        #expect(model.profile == nil)
    }

    @Test func continueOpensTheMarksOnlyWhenReady() async {
        let model = model(FakeCourseRouter())
        model.continueToMarks()
        #expect(model.phase == .drawing)

        await draw(square, on: model)
        model.continueToMarks()
        #expect(model.phase == .marking)

        model.backToDrawing()
        #expect(model.phase == .drawing)
        #expect(model.canUndo)
    }
}
