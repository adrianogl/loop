import FITReader
import Foundation
import GarminAPI
import Metrics
import Observation

@MainActor
@Observable
final class CourseEditorModel {
    private typealias C = CourseEditorConstants

    let start: Coordinate?
    var kind = CourseKind.loop {
        didSet { if kind != oldValue { kindChanged() } }
    }
    var isFreehand = false
    var name = ""
    var binding: CourseWorkoutType?
    private(set) var phase = CourseEditorPhase.drawing
    private(set) var path: [GarminCoursePoint] = []
    private(set) var elevation = CourseEditorElevation.none
    private(set) var profile: CourseEditorProfile?
    private(set) var saved: CourseSaveResult?
    private(set) var sketch: CourseSketch?
    private(set) var sketchFailed = false
    let marking: CourseEditorMarks

    private(set) var drawing = CourseEditorDrawing()
    private(set) var selection: CourseEditorSelection?
    private(set) var dragged: Coordinate?
    private(set) var replaced: [[Coordinate]] = []
    private var history: [CourseEditorChange] = []
    private var worker: Task<Void, Never>?
    private var saving: Task<CourseSaveResult, Never>?
    @ObservationIgnored private var job: CourseEditorJob?
    @ObservationIgnored private var nextId = 0
    @ObservationIgnored private var elevationTask: Task<Void, Never>?
    @ObservationIgnored private var requestedPath: [GarminCoursePoint]?
    @ObservationIgnored private let router: CourseRouting
    @ObservationIgnored private let elevating: CourseElevating?
    @ObservationIgnored private let elevationDelay: Duration
    @ObservationIgnored private let store: CourseStoring?
    @ObservationIgnored private let sketches: CourseSketching?

    init(
        router: CourseRouting, start: Coordinate?, elevating: CourseElevating? = nil, crossings: CourseCrossingSearching? = nil,
        store: CourseStoring? = nil, sketches: CourseSketching? = nil, sketch: CourseSketch? = nil,
        elevationDelay: Duration = CourseEditorConstants.elevationDelay
    ) {
        self.router = router
        self.start = start
        self.elevating = elevating
        self.elevationDelay = elevationDelay
        self.store = store
        self.sketches = sketches
        marking = CourseEditorMarks(crossings: crossings)
        if let sketch { restore(sketch) }
    }

    var measuredMeters: Double {
        let meters = path.last?.distance ?? 0
        return kind == .outAndBack ? meters * 2 : meters
    }

    var nominalMeters: Double { CourseRounding.nominalMeters(measuredMeters) }
    var taps: [CourseEditorTap] { drawing.taps }
    var hasDrawing: Bool { !taps.isEmpty }
    var canUndo: Bool { hasDrawing || !history.isEmpty }
    var isRouting: Bool { worker != nil }
    var canContinue: Bool { taps.count >= C.minimumTaps(kind) && !isRouting }
    var pendingPoints: [Coordinate] { taps.dropFirst().filter { $0.leg == nil }.map(\.point) }

    var isLocked: Bool { saving != nil }
    var isSaving: Bool { isLocked && saved == nil }

    var straightLegs: Int {
        taps.filter { $0.leg?.isStraight == true }.count + (closing?.isStraight == true ? 1 : 0)
    }

    var lastLegIsStraight: Bool {
        taps.last?.leg?.isStraight == true || closing?.isStraight == true
    }

    func tap(_ point: Coordinate) async {
        guard !repeatsLastTap(point) else { return }
        drawing.taps.append(CourseEditorTap(id: nextId, point: point, isFreehand: isFreehand))
        history.append(.tap)
        nextId += 1
        stopClosing()
        refresh()
        await settle()
    }

    func undo() {
        dragged = nil
        replaced = []
        if case .edit(let previous) = history.popLast() {
            stopWorker()
            drawing = previous
        } else {
            guard let removed = drawing.removeLast() else { return }
            if job == .leg(removed.id) { stopWorker() }
            stopClosing()
        }
        if highlight == nil { selection = nil }
        refresh()
    }

    func select(near place: Coordinate, metersPerPoint: Double) {
        select(found(near: place, metersPerPoint: metersPerPoint))
    }

    func deselect() {
        select(nil)
    }

    func drag(to place: Coordinate) {
        guard selectedPoint != nil else { return }
        dragged = place
    }

    func cancelDrag() {
        dragged = nil
    }

    func drop() {
        guard let place = dragged, let id = selectedPoint else { return }
        dragged = nil
        let before = highlight?.legs ?? []
        edit {
            guard $0.move(id, to: place) else { return false }
            replaced = before
            return true
        }
    }

    func setSelectionFreehand(_ isFreehand: Bool) {
        guard selectedIsFreehand != isFreehand || selectedLegFailed else { return }
        let before = highlight?.legs ?? []
        edit {
            switch selection {
            case .leg(let id, _): $0.setFreehand(isFreehand, leg: id)
            case .closing: $0.setClosingFreehand(isFreehand)
            case .point, nil: return false
            }
            replaced = before
            return true
        }
    }

    func splitSelection() {
        guard canSplitSelection else { return }
        let id = nextId
        edit {
            let isSplit = switch selection {
            case .leg(let leg, let place): $0.split(leg, at: place, newId: id)
            case .closing(let place): $0.splitClosing(at: place, newId: id)
            case .point, nil: false
            }
            guard isSplit else { return false }
            nextId += 1
            select(.point(id))
            return true
        }
    }

    func removeSelectedPoint() {
        guard let id = selectedPoint else { return }
        edit {
            $0.remove(id)
            select(nil)
            return true
        }
    }

    func settle() async {
        while let worker { await worker.value }
    }

    func settleElevation() async {
        var awaited: Task<Void, Never>?
        repeat {
            await settle()
            awaited = elevationTask
            await awaited?.value
        } while awaited != elevationTask || isRouting
    }

    func retryElevation() {
        guard elevation == .unavailable, elevating != nil else { return }
        requestedPath = nil
        elevation = .loading
        requestElevation()
    }

    func stop() {
        stopWorker()
        elevationTask?.cancel()
        marking.stop()
    }

    func continueToMarks() {
        guard canContinue, !isLocked else { return }
        deselect()
        marking.follow(path)
        phase = .marking
        retryElevation()
    }

    func backToDrawing() {
        guard !isLocked else { return }
        phase = .drawing
    }

    func save(name: String, binding: CourseWorkoutType?) async -> CourseSaveResult {
        if let saving { return await saving.value }
        let task = Task {
            await settleElevation()
            let course = CourseSave.drawn(storedPoints, name: name, kind: kind, marks: marks)
            let result = await store?.store(course, binding: binding) ?? .appOnly(course)
            saved = result
            if let sketch { _ = sketches?.remove(sketch.id) }
            if case .garmin = result { close() }
            return result
        }
        saving = task
        return await task.value
    }

    func saveSketch(at now: Date = .now) -> Bool {
        guard canSaveSketch, let sketches else { return false }
        let snapshot = snapshot(id: sketch?.id ?? UUID().uuidString, at: now)
        sketchFailed = !sketches.save(snapshot)
        guard !sketchFailed else { return false }
        sketch = snapshot
        stop()
        return true
    }

    func removeSketch() -> Bool {
        guard !isLocked, let sketch, sketches?.remove(sketch.id) == true else { return false }
        stop()
        return true
    }

    func close() {
        phase = .closed
    }

    private func restore(_ sketch: CourseSketch) {
        self.sketch = sketch
        name = sketch.name
        binding = sketch.binding
        isFreehand = sketch.isFreehand
        drawing.taps = sketch.taps
        nextId = (taps.map(\.id).max() ?? -1) + 1
        marking.restore(sketch.marks)
        kind = sketch.kind
        refresh()
        if sketch.isMarking { continueToMarks() }
    }

    private func select(_ selection: CourseEditorSelection?) {
        self.selection = selection
        dragged = nil
        replaced = []
    }

    private func edit(_ change: (inout CourseEditorDrawing) -> Bool) {
        var edited = drawing
        guard change(&edited) else { return }
        history.append(.edit(drawing))
        stopWorker()
        drawing = edited
        refresh()
    }

    private var storedPoints: [GarminCoursePoint] {
        guard case .ready(let points) = elevation else { return path }
        return points
    }

    private var closing: CourseEditorLeg? { kind == .loop ? taps.last?.closing : nil }

    private var origin: Coordinate? {
        CourseEditorGeometry.drawn(taps).first
    }

    private func repeatsLastTap(_ point: Coordinate) -> Bool {
        guard let last = taps.last else { return false }
        return [last.point, last.leg?.points.last].compactMap { $0 }.contains { CourseEditorGeometry.meters($0, point) < C.sameTapMeters }
    }

    private func kindChanged() {
        if kind != .loop { stopClosing() }
        updateProfile()
        refresh()
    }

    private func refresh() {
        rebuildPath()
        if worker == nil, nextJob() != nil {
            worker = Task { await work() }
        }
        if worker == nil { requestElevation() }
    }

    private func work() async {
        while let next = nextJob() {
            job = next
            let leg = await leg(for: next)
            guard !Task.isCancelled else { return }
            store(leg, for: next)
            rebuildPath()
        }
        job = nil
        worker = nil
        requestElevation()
    }

    private func stopWorker() {
        worker?.cancel()
        worker = nil
        job = nil
    }

    private func stopClosing() {
        if case .closing = job { stopWorker() }
    }

    private func nextJob() -> CourseEditorJob? {
        if let id = drawing.nextLeg { return .leg(id) }
        guard kind == .loop, taps.count > 1, let last = taps.last, last.closing == nil else { return nil }
        return .closing(last.id)
    }

    private func store(_ leg: CourseEditorLeg, for job: CourseEditorJob) {
        switch job {
        case .leg(let id):
            drawing.store(leg, for: id)
        case .closing(let id):
            if let index = drawing.index(of: id) { drawing.taps[index].closing = leg }
        }
    }

    private func leg(for job: CourseEditorJob) async -> CourseEditorLeg {
        switch job {
        case .leg(let id):
            guard let index = drawing.index(of: id), index > 0 else { return CourseEditorLeg(points: []) }
            let fixedStart = index == 1 ? drawing.fixedStart : drawing.place(at: index - 1)
            let fixedEnd = drawing.fixedEnd(of: index)
            return await route(
                from: fixedStart ?? taps[0].point, to: fixedEnd ?? taps[index].point, isFreehand: taps[index].isFreehand,
                keepsStart: fixedStart != nil, keepsEnd: fixedEnd != nil
            )
        case .closing(let id):
            guard let tap = taps.first(where: { $0.id == id }), let origin else { return CourseEditorLeg(points: []) }
            let from = tap.leg?.points.last ?? tap.point
            guard CourseEditorGeometry.meters(from, origin) >= C.sameSpotMeters else { return CourseEditorLeg(points: [from]) }
            return await route(from: from, to: origin, isFreehand: tap.closesFreehand, keepsStart: true, keepsEnd: true)
        }
    }

    private func route(from: Coordinate, to: Coordinate, isFreehand: Bool, keepsStart: Bool, keepsEnd: Bool) async -> CourseEditorLeg {
        guard !isFreehand else { return CourseEditorLeg(points: [from, to]) }
        guard let found = try? await router.path(from: from, to: to), found.count > 1,
              CourseEditorGeometry.joined(found, from: nil, to: nil) != nil,
              let points = CourseEditorGeometry.joined(found, from: keepsStart ? from : nil, to: keepsEnd ? to : nil)
        else { return CourseEditorLeg(points: [from, to], isStraight: true) }
        let gaps = [keepsStart ? found.first.map { CourseEditorGeometry.meters(from, $0) } : nil, keepsEnd ? found.last.map { CourseEditorGeometry.meters($0, to) } : nil]
        return CourseEditorLeg(points: points, isStraight: gaps.contains { ($0 ?? 0) > C.noticedJoinMeters })
    }

    private func rebuildPath() {
        var points = CourseEditorGeometry.drawn(taps)
        if pendingPoints.isEmpty, let closing { points += closing.points.dropFirst() }
        let updated = CourseEditorGeometry.measured(points)
        guard updated != path else { return }
        path = updated
        elevationTask?.cancel()
        requestedPath = nil
        elevation = path.count > 1 ? .loading : .none
        updateProfile()
    }

    private func requestElevation() {
        guard path.count > 1, requestedPath != path else { return }
        guard let elevating else {
            elevation = .unavailable
            return
        }
        let requested = path
        requestedPath = requested
        elevationTask = Task {
            try? await Task.sleep(for: elevationDelay)
            guard !Task.isCancelled else { return }
            let found = await elevating.elevation(of: requested)
            guard !Task.isCancelled else { return }
            elevation = found.map { .ready($0) } ?? .unavailable
            updateProfile()
        }
    }

    private func updateProfile() {
        guard case .ready(let points) = elevation else {
            profile = nil
            return
        }
        profile = CourseEditorProfile(points, kind: kind)
    }
}
