import FITReader
import GarminAPI
import Observation

@MainActor
@Observable
final class CourseEditorMarks {
    private(set) var draft = CourseMarksDraft() {
        didSet { passes = CourseMarks.passes(draft.marks, on: path) }
    }
    private(set) var passes: [CourseMarkPasses] = []
    private(set) var search = CourseCrossingState.idle

    @ObservationIgnored private var path: [GarminCoursePoint] = []
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private let crossings: CourseCrossingSearching?

    init(crossings: CourseCrossingSearching?) {
        self.crossings = crossings
    }

    func restore(_ sketch: CourseMarksSketch) {
        draft = CourseMarksDraft(sketch)
    }

    func follow(_ path: [GarminCoursePoint]) {
        guard path != self.path else { return }
        stop()
        self.path = path
        draft.move(to: path)
    }

    func toggle(_ kind: CourseMarkKind, near coordinate: Coordinate, reach: Double) {
        draft.toggle(kind, near: coordinate, on: path, reach: reach)
    }

    func load(retrying: Bool) async {
        if let task { return await task.value }
        guard let crossings, path.count > 1, search == .idle || retrying else { return }
        search = .loading
        let requested = path
        let running = Task {
            let found = await crossings.crossings(along: requested, retrying: retrying)
            guard !Task.isCancelled else { return }
            let suggested = await Self.suggested(requested, found.points)
            guard !Task.isCancelled else { return }
            draft.suggest(suggested)
            search = .done(found.gap)
            task = nil
        }
        task = running
        await running.value
    }

    func stop() {
        task?.cancel()
        task = nil
        search = .idle
    }

    private nonisolated static func suggested(_ path: [GarminCoursePoint], _ crossings: [Coordinate]) async -> [CourseMark] {
        CourseMarks.suggested(path: path, crossings: crossings)
    }
}
