import Foundation

enum CourseBindings {
    static func toggled(_ courseId: String, type: CourseWorkoutType, in library: CourseLibrary) -> CourseLibrary {
        var library = library
        let ids = toggled(courseId, in: library.typeBindings[type] ?? [], library: library)
        library.typeBindings[type] = ids.isEmpty ? nil : ids
        return library
    }

    static func added(_ courseId: String, type: CourseWorkoutType, to library: CourseLibrary) -> CourseLibrary {
        guard library.typeBindings[type]?.contains(courseId) != true else { return library }
        return toggled(courseId, type: type, in: library)
    }

    static func toggled(_ courseId: String, weekday: Int, type: CourseWorkoutType, in library: CourseLibrary) -> CourseLibrary {
        let current = library.dayBinding(weekday: weekday, type: type)?.courseIds ?? []
        return bound(toggled(courseId, in: current, library: library), weekday: weekday, type: type, in: library)
    }

    static func bound(_ courseIds: [String], weekday: Int, type: CourseWorkoutType, in library: CourseLibrary) -> CourseLibrary {
        var library = library
        library.dayBindings.removeAll { $0.weekday == weekday && $0.type == type }
        library.dayBindings.append(CourseDayBinding(weekday: weekday, type: type, courseIds: ordered(courseIds, library: library)))
        library.dayBindings.sort { ($0.weekday, $0.type.rawValue) < ($1.weekday, $1.type.rawValue) }
        return library
    }

    static func unbound(weekday: Int, type: CourseWorkoutType, in library: CourseLibrary) -> CourseLibrary {
        var library = library
        library.dayBindings.removeAll { $0.weekday == weekday && $0.type == type }
        return library
    }

    static func removed(_ courseId: String, from library: CourseLibrary) -> CourseLibrary {
        var library = library
        library.courses.removeAll { $0.id == courseId }
        library.typeBindings = library.typeBindings.compactMapValues { ids in
            let kept = ids.filter { $0 != courseId }
            return kept.isEmpty ? nil : kept
        }
        library.dayBindings = library.dayBindings.compactMap { binding in
            guard binding.courseIds.contains(courseId) else { return binding }
            var kept = binding
            kept.courseIds.removeAll { $0 == courseId }
            return kept.courseIds.isEmpty ? nil : kept
        }
        return library
    }

    private static func toggled(_ courseId: String, in ids: [String], library: CourseLibrary) -> [String] {
        ordered(ids.contains(courseId) ? ids.filter { $0 != courseId } : ids + [courseId], library: library)
    }

    private static func ordered(_ ids: [String], library: CourseLibrary) -> [String] {
        library.courses.map(\.id).filter(ids.contains)
    }
}
