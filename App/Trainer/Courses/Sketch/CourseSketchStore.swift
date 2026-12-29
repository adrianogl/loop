import Foundation

struct CourseSketchStore: Sendable {
    let url: URL
    let stamps: SyncDocumentStamp?

    private var file: JSONFileStore<CourseSketch> { JSONFileStore(url: url) }

    func all() -> [CourseSketch] {
        file.read()
    }

    func active() -> [CourseSketch] {
        all().filter { !$0.deleted }.sorted { $0.updatedAt > $1.updatedAt }
    }

    func save(_ sketch: CourseSketch) throws {
        try file.mutate { sketches in
            Self.put(sketch, in: &sketches)
            return true
        }
        bump()
    }

    func remove(_ id: String, at now: Date = .now) throws {
        let removed = try file.mutate { sketches in
            guard sketches.contains(where: { $0.id == id && !$0.deleted }) else { return false }
            Self.put(CourseSketch(id: id, updatedAt: now, deleted: true), in: &sketches)
            return true
        }
        if removed { bump() }
    }

    func merge(_ remote: [CourseSketch]) -> Bool {
        let applied = try? file.mutate { sketches in
            var changed = false
            for incoming in remote {
                guard let index = sketches.firstIndex(where: { $0.id == incoming.id }) else {
                    sketches.append(incoming)
                    changed = true
                    continue
                }
                guard incoming.updatedAt > sketches[index].updatedAt else { continue }
                sketches[index] = incoming
                changed = true
            }
            return changed
        }
        return applied ?? false
    }

    private static func put(_ sketch: CourseSketch, in sketches: inout [CourseSketch]) {
        guard let index = sketches.firstIndex(where: { $0.id == sketch.id }) else { return sketches.append(sketch) }
        var newer = sketch
        newer.updatedAt = max(sketch.updatedAt, sketches[index].updatedAt.addingTimeInterval(0.001))
        sketches[index] = newer
    }

    private func bump() {
        stamps?.bumpForLocalChange(newestEntry: all().map(\.updatedAt).max())
    }
}
