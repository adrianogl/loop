import FITReader
import Foundation
import Metrics
import Testing
@testable import loop

@MainActor
@Suite(.timeLimit(.minutes(1))) struct CourseEditorSelectionTests {
    private let line = [EditorPlane.point(0, 0), EditorPlane.point(1_000, 0), EditorPlane.point(1_000, 20), EditorPlane.point(1_000, 1_000)]
    private let detour = EditorPlane.point(1_400, 10)

    private func crossing(_ kind: CourseKind = .pointToPoint) async -> (CourseEditorModel, FakeCourseRouter) {
        let near = line[1], far = line[2], detour = detour
        let router = FakeCourseRouter { $0 == near && $1 == far ? [$0, detour, $1] : [$0, $1] }
        let model = CourseEditorModel(router: router, start: nil, elevationDelay: .zero)
        model.kind = kind
        for point in line { await model.tap(point) }
        return (model, router)
    }

    private func coordinates(_ model: CourseEditorModel) -> [Coordinate] {
        model.path.map { Coordinate(lat: $0.latitude, lon: $0.longitude) }
    }

    private func isContinuous(_ model: CourseEditorModel) -> Bool {
        let legs = model.taps.dropFirst().compactMap(\.leg)
        return legs.count == max(model.taps.count - 1, 0)
            && zip(legs, legs.dropFirst()).allSatisfy { CourseEditorGeometry.meters($0.points.last!, $1.points.first!) < 1 }
    }

    @Test func straightLineCrossesTheStreetAndKeepsTheRest() async {
        let (model, router) = await crossing()
        #expect(model.measuredMeters > 2_700)
        let calls = router.calls.count

        model.select(near: detour, metersPerPoint: 1)
        #expect(model.selectedIsFreehand == false)
        #expect(model.highlight?.ends == [line[1], line[2]])
        model.setSelectionFreehand(true)
        await model.settle()

        #expect(coordinates(model) == line)
        #expect(model.measuredMeters.rounded() == 2_000)
        #expect(router.calls.count == calls)
        #expect(model.straightLegs == 0)
        #expect(model.replaced == [[line[1], detour, line[2]]])

        model.setSelectionFreehand(false)
        await model.settle()
        #expect(model.measuredMeters > 2_700)
        #expect(router.calls.count == calls + 1)
    }

    @Test func startAndFinishKeepTheirOwnMarkers() async {
        let (model, _) = await crossing()
        model.select(near: line[2], metersPerPoint: 0.5)
        #expect(model.highlight?.ends == [line[1]])
        model.select(near: EditorPlane.point(400, 0), metersPerPoint: 1)
        #expect(model.highlight?.ends == [line[1]])
    }

    @Test func undoRevertsTheLastChangeOnly() async {
        let (model, _) = await crossing()
        let before = model.path
        model.select(near: detour, metersPerPoint: 1)
        model.setSelectionFreehand(true)
        await model.settle()

        model.undo()
        #expect(model.path == before)
        #expect(model.taps.count == 4)
        model.undo()
        #expect(model.taps.count == 3)
    }

    @Test func movingAPointRemakesOnlyItsNeighbors() async {
        let (model, router) = await crossing()
        let calls = router.calls.count
        let place = EditorPlane.point(500, 300)
        model.select(near: line[1], metersPerPoint: 1)
        #expect(model.selectedPoint == model.taps[1].id)
        model.drag(to: place)
        #expect(model.highlight?.point == place)
        #expect(model.taps[1].point == line[1])
        model.drop()
        #expect(isContinuous(model))
        await model.settle()

        #expect(coordinates(model) == [line[0], place, line[2], line[3]])
        #expect(router.calls.count == calls + 2)
        #expect(isContinuous(model))
        model.undo()
        #expect(model.taps[1].point == line[1])
    }

    @Test func movedPointThatSnapsToTheStreetStaysConnected() async {
        let place = EditorPlane.point(500, 300), street = EditorPlane.point(500, 340)
        let router = FakeCourseRouter { from, to in [from, to == place ? street : to] }
        let model = CourseEditorModel(router: router, start: nil, elevationDelay: .zero)
        model.kind = .pointToPoint
        for point in line { await model.tap(point) }
        model.select(near: line[1], metersPerPoint: 1)
        model.drag(to: place)
        model.drop()
        await model.settle()
        #expect(coordinates(model) == [line[0], street, line[2], line[3]])
        #expect(isContinuous(model))
    }

    @Test func movingTheStartOfALoopMovesTheReturn() async {
        let (model, _) = await crossing(.loop)
        let place = EditorPlane.point(-200, 100)
        model.select(near: line[0], metersPerPoint: 1)
        model.drag(to: place)
        model.drop()
        await model.settle()
        #expect(coordinates(model).first == place)
        #expect(coordinates(model).last == place)
    }

    @Test func dragThatStopsOnTheNeighborChangesNothing() async {
        let (model, _) = await crossing()
        let before = model.path
        model.select(near: line[1], metersPerPoint: 1)
        model.drag(to: line[0])
        model.drop()
        #expect(model.path == before)
        model.drag(to: EditorPlane.point(500, 300))
        model.cancelDrag()
        #expect(model.path == before)
        #expect(model.dragged == nil)
    }

    @Test func addsAPointWithoutChangingThePath() async {
        let (model, router) = await crossing()
        let before = model.measuredMeters
        let calls = router.calls.count
        model.select(near: EditorPlane.point(400, 5), metersPerPoint: 1)
        #expect(model.selectedKilometer?.rounded() == 400)
        model.splitSelection()

        #expect(model.taps.count == 5)
        #expect(model.selectedPoint == model.taps[1].id)
        #expect(Set(model.taps.map(\.id)).count == 5)
        #expect(abs(model.measuredMeters - before) < 1)
        #expect(router.calls.count == calls)
        #expect(isContinuous(model))
    }

    @Test func removingAMiddlePointJoinsTheNeighbors() async {
        let (model, _) = await crossing()
        model.select(near: line[2], metersPerPoint: 0.5)
        model.removeSelectedPoint()
        await model.settle()
        #expect(coordinates(model) == [line[0], line[1], line[3]])
        #expect(model.selection == nil)
        model.undo()
        await model.settle()
        #expect(model.taps.count == 4)
    }

    @Test func removingTheEndsKeepsTheRest() async {
        let (model, _) = await crossing(.loop)
        model.select(near: line[0], metersPerPoint: 1)
        model.removeSelectedPoint()
        await model.settle()
        #expect(coordinates(model).first == line[1])
        #expect(coordinates(model).last == line[1])
        model.select(near: line[3], metersPerPoint: 1)
        model.removeSelectedPoint()
        await model.settle()
        #expect(model.taps.count == 2)
        #expect(coordinates(model).last == line[1])
    }

    @Test func removingEverythingCanBeUndone() async {
        let model = CourseEditorModel(router: FakeCourseRouter(), start: nil, elevationDelay: .zero)
        await model.tap(line[0])
        model.select(near: line[0], metersPerPoint: 1)
        model.removeSelectedPoint()
        #expect(!model.hasDrawing)
        #expect(!model.canSaveSketch)
        #expect(model.canUndo)
        model.undo()
        #expect(model.taps.map(\.point) == [line[0]])
    }

    @Test func theReturnOfALoopCanBeCorrected() async {
        let end = line[3], start = line[0], far = EditorPlane.point(-500, 900)
        let router = FakeCourseRouter { $0 == end && $1 == start ? [$0, far, $1] : [$0, $1] }
        let model = CourseEditorModel(router: router, start: nil, elevationDelay: .zero)
        for point in line { await model.tap(point) }
        model.select(near: far, metersPerPoint: 1)
        guard case .closing = model.selection else { Issue.record("sem trecho de volta"); return }
        model.setSelectionFreehand(true)
        await model.settle()
        #expect(coordinates(model) == line + [start])
        #expect(!model.isFreehand)

        model.splitSelection()
        #expect(model.taps.count == 5)
        #expect(coordinates(model).last == start)
        #expect(isContinuous(model))
    }

    @Test func correctionDuringRoutingKeepsEverythingConnected() async {
        let (model, router) = await crossing()
        let next = router.calls.count
        router.heldCalls = [next]
        model.select(near: line[1], metersPerPoint: 1)
        model.drag(to: EditorPlane.point(500, 300))
        model.drop()
        await router.waitForCall(next)
        #expect(!model.canContinue)
        model.drag(to: EditorPlane.point(600, 200))
        model.drop()
        router.release(next)
        await model.settle()
        #expect(coordinates(model) == [line[0], EditorPlane.point(600, 200), line[2], line[3]])
    }

    @Test func holdAwayFromTheDrawingSelectsNothing() async {
        let (model, _) = await crossing()
        model.select(near: EditorPlane.point(-3_000, 3_000), metersPerPoint: 1)
        #expect(model.selection == nil)
        model.select(near: line[1], metersPerPoint: 1)
        model.deselect()
        #expect(model.highlight == nil)
    }

    @Test func sketchKeepsTheCorrection() async throws {
        let sketches = CourseSketchModel(store: CourseSketchStore(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/r.json"), stamps: nil))
        let router = FakeCourseRouter()
        let model = CourseEditorModel(router: router, start: nil, sketches: sketches, elevationDelay: .zero)
        for point in line { await model.tap(point) }
        let next = router.calls.count
        router.heldCalls = [next]
        let place = EditorPlane.point(500, 300)
        model.select(near: line[1], metersPerPoint: 1)
        model.drag(to: place)
        model.drop()
        await router.waitForCall(next)
        #expect(model.saveSketch())
        router.release(next)

        let reopened = CourseEditorModel(router: FakeCourseRouter(), start: nil, sketches: sketches, sketch: try #require(sketches.sketches.first), elevationDelay: .zero)
        await reopened.settle()
        #expect(coordinates(reopened) == [line[0], place, line[2], line[3], line[0]])
        #expect(!reopened.hasUnsavedWork)
        reopened.select(near: EditorPlane.point(500, 500), metersPerPoint: 1)
        reopened.setSelectionFreehand(true)
        #expect(reopened.hasUnsavedWork)
    }

    @Test func textsNameThePlace() {
        #expect(CourseEditorText.legTitle(meters: 20_100, isClosing: false) == "Trecho no km 20,1")
        #expect(CourseEditorText.legTitle(meters: 20_100, isClosing: true) == "Volta até a largada")
        #expect(CourseEditorText.pointTitle(meters: 0, isStart: true) == "Largada")
        #expect(CourseEditorText.legLength(20) == "20 m entre os dois pontos")
        #expect(CourseEditorText.legLength(1_200) == "1,2 km entre os dois pontos")
        #expect(CourseEditorText.hint(hasStart: true, isFreehand: false, isRouting: false, hasPath: true) == "Toque para continuar. Segure para corrigir.")
    }
}
