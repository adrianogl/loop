import FITReader
import Foundation
import GarminAPI
import Metrics
import Testing
@testable import loop

@MainActor
@Suite(.timeLimit(.minutes(1))) struct CourseEditorMarksTests {
    private let square = [EditorPlane.point(0, 0), EditorPlane.point(1_000, 0), EditorPlane.point(1_000, 1_000)]

    private func marking(
        _ points: [Coordinate]? = nil, kind: CourseKind = .loop, elevation: FakeCourseElevation? = nil, crossings: FakeCourseCrossings? = nil,
        store: FakeCourseStore? = nil
    ) async -> CourseEditorModel {
        let model = CourseEditorModel(
            router: FakeCourseRouter(), start: nil, elevating: elevation, crossings: crossings, store: store, elevationDelay: .zero
        )
        model.kind = kind
        for point in points ?? square { await model.tap(point) }
        model.continueToMarks()
        return model
    }

    private func meters(_ model: CourseEditorModel, _ kind: CourseMarkKind) -> [Double] {
        model.marks.filter { $0.kind == kind }.map { $0.meters.rounded() }
    }

    @Test func tapNearAMarkRemovesIt() async {
        let model = await marking()
        model.toggleMark(kind: .water, near: EditorPlane.point(500, 0))

        model.toggleMark(kind: .water, near: EditorPlane.point(520, 0))

        #expect(model.marks.isEmpty)
    }

    @Test func waterBesideACrossingKeepsBoth() async {
        let model = await marking(crossings: FakeCourseCrossings([EditorPlane.point(500, 0)]))
        await model.loadCrossings()

        model.toggleMark(kind: .water, near: EditorPlane.point(505, 0))
        #expect(meters(model, .water) == [505])
        #expect(meters(model, .crossing) == [500])
        #expect(!model.hasChangedCrossings)

        model.toggleMark(kind: .water, near: EditorPlane.point(502, 0))
        #expect(meters(model, .water).isEmpty)
        #expect(meters(model, .crossing) == [500])
    }

    @Test func waterOnAStemOfTheLoopCountsOnTheWayBack() async {
        let model = await marking([
            EditorPlane.point(0, 0), EditorPlane.point(1_000, 0), EditorPlane.point(1_000, 1_000), EditorPlane.point(2_000, 1_000), EditorPlane.point(1_000, 0),
        ])

        model.toggleMark(kind: .water, near: EditorPlane.point(400, 0))

        let total = model.measuredMeters.rounded()
        #expect(model.markPositions.water.map { $0.rounded() } == [400, total - 400])
        #expect(model.drawnPositions.water.map { $0.rounded() } == [400, total - 400])
    }

    @Test func tapElsewhereAddsIt() async {
        let model = await marking()
        model.toggleMark(kind: .water, near: EditorPlane.point(500, 0))

        model.toggleMark(kind: .crossing, near: EditorPlane.point(1_040, 300))

        #expect(meters(model, .water) == [500])
        #expect(meters(model, .crossing) == [1_300])
        let added = model.marks.last.map(CourseMarks.coordinate)
        #expect(added.map { CourseEditorGeometry.meters($0, EditorPlane.point(1_000, 300)) < 1 } == true)
    }

    @Test func tapFarFromThePathIsIgnored() async {
        let model = await marking()

        model.toggleMark(kind: .water, near: EditorPlane.point(500, -400))

        #expect(model.marks.isEmpty)
    }

    @Test func zoomedOutTapReachesTheMarkUnderTheFinger() async {
        let model = await marking()
        model.toggleMark(kind: .water, near: EditorPlane.point(500, 0))

        model.toggleMark(kind: .water, near: EditorPlane.point(600, 0), reach: 150)

        #expect(model.marks.isEmpty)
    }

    @Test func suggestionsArriveAlongsideTheUserMarks() async {
        let crossings = FakeCourseCrossings([EditorPlane.point(300, 5), EditorPlane.point(1_000, 500), EditorPlane.point(700, 5)])
        crossings.isHeld = true
        let model = await marking(crossings: crossings)
        let search = Task { await model.loadCrossings() }
        await EditorWait.until { model.crossingState == .loading }
        model.toggleMark(kind: .water, near: EditorPlane.point(100, 0))
        model.toggleMark(kind: .crossing, near: EditorPlane.point(720, 0))

        crossings.release()
        await search.value

        #expect(meters(model, .water) == [100])
        #expect(meters(model, .crossing) == [300, 720, 1_500])
        #expect(model.crossingState == .done(.none))
    }

    @Test func removedSuggestionDoesNotComeBack() async {
        let crossings = FakeCourseCrossings([EditorPlane.point(300, 0), EditorPlane.point(700, 0)], gap: .failed)
        let model = await marking(crossings: crossings)
        await model.loadCrossings()
        #expect(!model.hasChangedCrossings)

        model.toggleMark(kind: .crossing, near: EditorPlane.point(300, 0))
        await model.loadCrossings(retrying: true)

        #expect(meters(model, .crossing) == [700])
        #expect(model.hasChangedCrossings)
        #expect(crossings.requests.map(\.retrying) == [false, true])
    }

    @Test func waterDoesNotCountAsAChangeInTheCrossings() async {
        let model = await marking(crossings: FakeCourseCrossings([EditorPlane.point(300, 0)]))
        await model.loadCrossings()

        model.toggleMark(kind: .water, near: EditorPlane.point(600, 0))

        #expect(!model.hasChangedCrossings)
    }

    @Test func samePathIsNotSearchedTwice() async {
        let crossings = FakeCourseCrossings([EditorPlane.point(300, 0)])
        let model = await marking(crossings: crossings)
        await model.loadCrossings()
        let marks = model.marks

        model.backToDrawing()
        model.continueToMarks()
        await model.loadCrossings()

        #expect(crossings.requests.count == 1)
        #expect(model.marks == marks)
    }

    @Test func changingThePathDropsSuggestionsAndMovesTheUserMarks() async {
        let crossings = FakeCourseCrossings([EditorPlane.point(300, 0)])
        let model = await marking(crossings: crossings)
        await model.loadCrossings()
        model.toggleMark(kind: .water, near: EditorPlane.point(600, 0))
        model.toggleMark(kind: .water, near: EditorPlane.point(500, 500))
        crossings.isHeld = true

        model.backToDrawing()
        await model.tap(EditorPlane.point(0, 1_000))
        model.continueToMarks()

        #expect(meters(model, .water) == [600])
        #expect(meters(model, .crossing).isEmpty)
        #expect(model.crossingState == .idle)
        let search = Task { await model.loadCrossings() }
        await EditorWait.until { model.crossingState == .loading }
        crossings.release()
        await search.value
        #expect(meters(model, .crossing) == [300])
    }

    @Test func lateSearchOfAnOlderPathIsIgnored() async {
        let crossings = FakeCourseCrossings([EditorPlane.point(300, 0)])
        crossings.isHeld = true
        let model = await marking(crossings: crossings)
        let search = Task { await model.loadCrossings() }
        await EditorWait.until { crossings.requests.count == 1 }

        model.backToDrawing()
        await model.tap(EditorPlane.point(0, 1_000))
        model.continueToMarks()
        crossings.release()
        await search.value

        #expect(model.marks.isEmpty)
        #expect(model.crossingState == .idle)
    }

    @Test func outAndBackMarksAppearBothWaysOnTheStripAndOnceInTheRow() async {
        let model = await marking(kind: .outAndBack)

        model.toggleMark(kind: .water, near: EditorPlane.point(400, 0))

        #expect(model.markPositions.water.map { $0.rounded() } == [400, 3_600])
        #expect(model.drawnPositions.water.map { $0.rounded() } == [400])
    }

    @Test func marksSurviveSaving() async throws {
        let store = FakeCourseStore()
        let model = await marking(elevation: FakeCourseElevation(), crossings: FakeCourseCrossings([EditorPlane.point(1_000, 500)]), store: store)
        await model.loadCrossings()
        model.toggleMark(kind: .water, near: EditorPlane.point(400, 0))
        let marks = model.marks

        let result = await model.save(name: " Parque ", binding: .easy)

        let saved = result.course
        #expect(saved.name == "Parque")
        #expect(saved.kind == .loop)
        #expect(saved.marks.map(\.id) == marks.map(\.id))
        #expect(zip(saved.marks, marks).allSatisfy { abs($0.meters - $1.meters) < 1 && $0.kind == $1.kind })
        #expect(saved.points.allSatisfy { $0.alt != nil })
        #expect(abs(saved.meters - model.measuredMeters) < 1)
        #expect(store.stored.map(\.binding) == [.easy])
        #expect(model.phase == .closed)
    }

    @Test func savesWithoutAltitudeOrCrossings() async {
        let model = await marking(elevation: FakeCourseElevation(altitude: nil), crossings: FakeCourseCrossings([], gap: .failed), store: FakeCourseStore())
        await model.loadCrossings()

        let saved = await model.save(name: "Parque", binding: nil).course

        #expect(model.crossingState == .done(.failed))
        #expect(saved.points.count > 2)
        #expect(saved.points.allSatisfy { $0.alt == nil })
        #expect(saved.marks.isEmpty)
        #expect(!CourseText.summary(saved).contains("↑"))
    }

    @Test func savingWaitsForTheAltitude() async {
        let elevation = FakeCourseElevation()
        elevation.heldCalls = [0]
        let model = await marking(Array(square.prefix(2)), kind: .outAndBack, elevation: elevation, store: FakeCourseStore())
        await elevation.waitForCall(0)

        let result = Task { await model.save(name: "Parque", binding: nil) }
        await EditorWait.until { model.isSaving }
        #expect(model.saved == nil)
        elevation.release(0)

        #expect(await result.value.course.points.allSatisfy { $0.alt != nil })
    }

    @Test func doubleTapSavesOnce() async {
        let store = FakeCourseStore()
        let model = await marking(store: store)

        async let first = model.save(name: "Parque", binding: nil)
        async let second = model.save(name: "Parque", binding: nil)
        let results = await [first, second]
        _ = await model.save(name: "Outro", binding: nil)

        #expect(store.stored.count == 1)
        #expect(results[0] == results[1])
    }

    @Test func courseSavedOnlyInTheAppStaysOpenAndLocked() async {
        let store = FakeCourseStore(fails: true)
        let model = await marking(store: store)
        _ = await model.save(name: "Parque", binding: nil)
        #expect(model.phase == .marking)
        #expect(!model.isSaving)

        model.toggleMark(kind: .water, near: EditorPlane.point(400, 0))
        model.backToDrawing()
        #expect(model.marks.isEmpty)
        #expect(model.phase == .marking)

        model.close()
        #expect(model.phase == .closed)
    }
}
