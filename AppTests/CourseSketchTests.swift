import FITReader
import Foundation
import Metrics
import RemoteSync
import Testing
@testable import loop

@MainActor
@Suite(.timeLimit(.minutes(1))) struct CourseSketchTests {
    private let square = [EditorPlane.point(0, 0), EditorPlane.point(1_000, 0), EditorPlane.point(1_000, 1_000)]
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func store() -> CourseSketchStore {
        CourseSketchStore(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/rascunhos.json"), stamps: nil)
    }

    private func editor(
        _ sketches: CourseSketchModel, sketch: CourseSketch? = nil, router: FakeCourseRouter = FakeCourseRouter(), crossings: FakeCourseCrossings? = nil,
        store: FakeCourseStore? = nil
    ) -> CourseEditorModel {
        CourseEditorModel(router: router, start: nil, crossings: crossings, store: store, sketches: sketches, sketch: sketch, elevationDelay: .zero)
    }

    private func drawn(_ sketches: CourseSketchModel, kind: CourseKind = .loop, store: FakeCourseStore? = nil) async -> CourseEditorModel {
        let model = editor(sketches, store: store)
        model.kind = kind
        for point in square { await model.tap(point) }
        return model
    }

    @Test func reopensWhereTheDrawingStopped() async throws {
        let sketches = CourseSketchModel(store: store())
        let model = await drawn(sketches)
        model.isFreehand = true
        #expect(model.saveSketch())

        let router = FakeCourseRouter()
        let reopened = editor(sketches, sketch: try #require(sketches.sketches.first), router: router)
        await reopened.settle()
        #expect(router.calls.isEmpty)
        #expect(reopened.path == model.path)
        #expect(reopened.isFreehand)
        #expect(reopened.phase == .drawing)
        #expect(!reopened.hasUnsavedWork)

        reopened.undo()
        await reopened.settle()
        #expect(reopened.taps.count == 2)
        #expect(reopened.hasUnsavedWork)
        await reopened.tap(EditorPlane.point(0, 1_000))
        #expect(Set(reopened.taps.map(\.id)).count == 3)
    }

    @Test func keepsOnlyTheClosingInUse() async throws {
        let sketches = CourseSketchModel(store: store())
        let model = await drawn(sketches)
        #expect(model.saveSketch())
        #expect(try #require(sketches.sketches.first).taps.map { $0.closing != nil } == [false, false, true])

        let router = FakeCourseRouter()
        let reopened = editor(sketches, sketch: try #require(sketches.sketches.first), router: router)
        reopened.undo()
        await reopened.settle()
        #expect(router.calls.count == 1)
        #expect(reopened.measuredMeters.rounded() == 2_000)

        reopened.kind = .outAndBack
        #expect(reopened.saveSketch())
        #expect(try #require(sketches.sketches.first).taps.allSatisfy { $0.closing == nil })
    }

    @Test func keepsTheMarksTheNameAndTheStep() async throws {
        let sketches = CourseSketchModel(store: store())
        let model = await drawn(sketches, kind: .pointToPoint)
        model.continueToMarks()
        model.toggleMark(kind: .water, near: EditorPlane.point(500, 0))
        model.name = "Casa ao parque"
        model.binding = .long
        #expect(model.saveSketch())

        let reopened = editor(sketches, sketch: try #require(sketches.sketches.first))
        #expect(reopened.phase == .marking)
        #expect(reopened.kind == .pointToPoint)
        #expect(reopened.marks.map(\.id) == model.marks.map(\.id))
        #expect(reopened.marks.first?.meters.rounded() == 500)
        #expect(reopened.name == "Casa ao parque")
        #expect(reopened.binding == .long)
        #expect(!reopened.hasUnsavedWork)
        reopened.name = "Outro"
        #expect(reopened.hasUnsavedWork)
    }

    @Test func routesTheStretchThatWasStillLoading() async throws {
        let sketches = CourseSketchModel(store: store())
        let router = FakeCourseRouter()
        router.heldCalls = [0]
        let model = editor(sketches, router: router)
        model.kind = .pointToPoint
        await model.tap(square[0])
        let tapping = Task { await model.tap(square[1]) }
        while router.calls.isEmpty { await Task.yield() }
        #expect(model.saveSketch())
        router.release(0)
        await tapping.value
        let sketch = try #require(sketches.sketches.first)
        #expect(sketch.meters == nil)

        let reopened = editor(sketches, sketch: sketch)
        await reopened.settle()
        #expect(reopened.measuredMeters.rounded() == 1_000)
    }

    @Test func savingAgainUpdatesTheSameSketch() async throws {
        let sketches = CourseSketchModel(store: store())
        let model = await drawn(sketches)
        #expect(model.saveSketch(at: now))
        let reopened = editor(sketches, sketch: try #require(sketches.sketches.first))
        reopened.undo()
        #expect(reopened.saveSketch(at: now))
        #expect(sketches.sketches.count == 1)
        #expect(sketches.sketches.first?.taps.count == 2)
    }

    @Test(arguments: [false, true]) func savingTheCourseRemovesTheSketch(onlyInTheApp: Bool) async throws {
        let sketches = CourseSketchModel(store: store())
        #expect(await drawn(sketches).saveSketch())
        let courses = FakeCourseStore(fails: onlyInTheApp)
        let reopened = editor(sketches, sketch: try #require(sketches.sketches.first), store: courses)
        reopened.continueToMarks()
        _ = await reopened.save(name: "Volta", binding: nil)
        #expect(courses.stored.count == 1)
        #expect(sketches.sketches.isEmpty)
        #expect(!reopened.canSaveSketch)
    }

    @Test func emptyDrawingIsNotASketch() {
        let sketches = CourseSketchModel(store: store())
        let model = editor(sketches)
        #expect(!model.canSaveSketch)
        #expect(!model.saveSketch())
        #expect(sketches.sketches.isEmpty)
    }

    @Test func failedWriteKeepsTheDrawingOpen() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try Data().write(to: folder)
        let model = await drawn(CourseSketchModel(store: CourseSketchStore(url: folder.appending(path: "rascunhos.json"), stamps: nil)))
        #expect(!model.saveSketch())
        #expect(model.sketchFailed)
        #expect(model.sketch == nil)
    }

    @Test func devicesKeepEachOthersSketches() throws {
        let phone = store()
        let pad = store()
        try phone.save(CourseSketch(id: "a", updatedAt: now))
        try pad.save(CourseSketch(id: "b", updatedAt: now))
        #expect(phone.merge(pad.all()))
        #expect(Set(phone.active().map(\.id)) == ["a", "b"])
        #expect(!phone.merge(pad.all()))
    }

    @Test func removedSketchDoesNotComeBack() throws {
        let phone = store()
        let pad = store()
        try phone.save(CourseSketch(id: "a", name: "Volta", updatedAt: now))
        _ = pad.merge(phone.all())
        try phone.remove("a", at: now)
        #expect(!phone.merge(pad.all()))
        #expect(pad.merge(phone.all()))
        #expect(pad.active().isEmpty)
        #expect(pad.all().first?.name == "")
    }

    @Test func syncSendsAndReceives() throws {
        let defaults = try #require(UserDefaults(suiteName: "CourseSketchTests-\(UUID().uuidString)"))
        let other = try #require(UserDefaults(suiteName: "CourseSketchTests-\(UUID().uuidString)"))
        func stamps(_ defaults: UserDefaults) -> SyncDocumentStamp {
            SyncDocumentStamp(defaults: defaults, syncedKey: CourseSketchConstants.syncedStampKey, documentKey: CourseSketchConstants.documentStampKey)
        }
        let phone = CourseSketchStore(url: store().url, stamps: stamps(defaults))
        let pad = CourseSketchStore(url: store().url, stamps: stamps(other))
        let sender = CourseSketchSyncStore(store: phone, defaults: defaults)
        let receiver = CourseSketchSyncStore(store: pad, defaults: other)
        try phone.save(CourseSketch(id: "a", name: "Volta", taps: [CourseEditorTap(id: 0, point: square[0], isFreehand: false)], updatedAt: now))
        let blobs = sender.pendingBlobs()
        let blob = try #require(blobs.first)
        #expect(receiver.apply(blob))
        #expect(pad.active() == phone.active())
        #expect(receiver.pendingBlobs().isEmpty)
        sender.markBlobsPushed(blobs)
        #expect(sender.pendingBlobs().isEmpty)
    }

    @Test func cardDescribesTheSketch() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Sao_Paulo"))
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 12, minute: 40)))
        let later = day.addingTimeInterval(3_600)
        var sketch = CourseSketch(id: "a", kind: .pointToPoint, meters: 6_050, updatedAt: day)
        #expect(CourseSketchText.name(sketch) == "Rascunho")
        #expect(CourseSketchText.detail(sketch, now: later, calendar: calendar) == "Ponto a ponto · 6 km · hoje, 12:40")
        #expect(CourseSketchText.savedAt(day, now: day.addingTimeInterval(86_400), calendar: calendar) == "ontem, 12:40")
        #expect(CourseSketchText.savedAt(day, now: day.addingTimeInterval(3 * 86_400), calendar: calendar) == "29 de dez., 12:40")
        sketch.meters = nil
        sketch.name = "Casa ao parque"
        #expect(CourseSketchText.name(sketch) == "Casa ao parque")
        #expect(CourseSketchText.detail(sketch, now: later, calendar: calendar) == "Ponto a ponto · hoje, 12:40")
    }

    @Test func leavingOffersTheSketchFirst() {
        for content in [CourseSketchText.leaveNew, CourseSketchText.leaveSketch] {
            #expect(content.saveTitle == "Salvar rascunho")
            #expect(content.style == .destructive)
        }
    }
}
