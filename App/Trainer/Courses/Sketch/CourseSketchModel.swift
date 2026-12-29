import Foundation
import Observation

@MainActor
@Observable
final class CourseSketchModel: CourseSketching {
    private(set) var sketches: [CourseSketch]
    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored private let store: CourseSketchStore

    init(store: CourseSketchStore) {
        self.store = store
        sketches = store.active()
    }

    func sketch(_ id: String) -> CourseSketch? {
        sketches.first { $0.id == id }
    }

    func reload() {
        let latest = store.active()
        if latest != sketches { sketches = latest }
    }

    func save(_ sketch: CourseSketch) -> Bool {
        change { try store.save(sketch) }
    }

    func remove(_ id: String) -> Bool {
        change { try store.remove(id) }
    }

    private func change(_ write: () throws -> Void) -> Bool {
        guard (try? write()) != nil else { return false }
        reload()
        onChange?()
        return true
    }
}
