import Foundation
import GarminAPI
import Insights
import LoopCore

extension TrainerModel {
    func reloadCourseLibrary() {
        let latest = courseLibraryStore.library()
        if latest != courseLibrary { setCourseLibrary(latest) }
    }

    func saveCourseLibrary(_ library: CourseLibrary) {
        guard library != courseLibrary else { return }
        try? courseLibraryStore.save(library)
        setCourseLibrary(courseLibraryStore.library())
        onChange()
    }

    func resolvedCourse(for workout: TrainerWorkout) -> ResolvedCourse? {
        CourseResolver.resolve(workout, library: courseLibrary, overrides: plan?.courseOverrides ?? [:])
    }

    func coursed(_ workout: TrainerWorkout) -> TrainerWorkout {
        CourseResolver.coursed(workout, resolvedCourse(for: workout))
    }

    func dayLine(_ row: TrainerDayRow) -> TrainerDayLine {
        guard row.run == nil, let course = resolvedCourse(for: row.workout) else {
            return TrainerText.dayLine(row.workout, strength: row.strength, longStage: row.longStage, estimate: row.estimate)
        }
        let estimate = timeEstimate(CourseResolver.coursed(row.workout, course)) ?? row.estimate
        let line = TrainerText.dayLine(row.workout, strength: row.strength, longStage: row.longStage, estimate: estimate)
        let detail = [line.detail, CourseRouteText.line(course)].filter { !$0.isEmpty }.joined(separator: CourseText.separator)
        return TrainerDayLine(title: line.title, detail: detail, tags: line.tags)
    }

    func addGarminCourse(_ summary: GarminCourseSummary, name: String, client: GarminAccountClient) async throws {
        let points = try await GarminCourses.points(client: client, id: summary.id)
        guard points.count > 1 else { throw GarminCoursesError.tooFewPoints }
        let course = CourseResolver.saved(
            id: UUID().uuidString, name: name, garminCourseId: summary.id, origin: .garmin, points: points, gain: summary.elevationGain
        )
        var library = courseLibrary
        library.courses.append(course)
        saveCourseLibrary(library)
    }

    func addSavedCourse(_ course: SavedCourse, binding: CourseWorkoutType?) {
        saveCourseLibrary(CourseSave.added(course, binding: binding, to: courseLibrary))
    }

    func joinAppOnlyCourses(_ summaries: [GarminCourseSummary], points: (Int64) async throws -> [GarminCoursePoint]) async {
        var taken = Set(courseLibrary.courses.compactMap(\.garminCourseId))
        var joins: [(courseId: String, garminCourseId: Int64)] = []
        for course in courseLibrary.courses where course.origin == .appOnly {
            for summary in CourseSave.joinCandidates(course, summaries: summaries, taken: taken) {
                guard let garmin = try? await points(summary.id), CourseSave.joins(course, garmin: garmin) else { continue }
                joins.append((course.id, summary.id))
                taken.insert(summary.id)
                break
            }
        }
        guard !joins.isEmpty else { return }
        saveCourseLibrary(joins.reduce(courseLibrary) { CourseSave.joined($0, courseId: $1.courseId, garminCourseId: $1.garminCourseId) })
    }

    func joinAppOnlyCourses(client: GarminAccountClient, summaries: [GarminCourseSummary]? = nil) async {
        guard courseLibrary.courses.contains(where: { $0.origin == .appOnly }) else { return }
        let fetched: [GarminCourseSummary]?
        if let summaries { fetched = summaries } else { fetched = try? await GarminCourses.list(client: client) }
        guard let list = fetched else { return }
        await joinAppOnlyCourses(list) { try await GarminCourses.points(client: client, id: $0) }
    }

    func removeCourse(_ id: String) {
        var library = courseLibrary
        library.courses.removeAll { $0.id == id }
        library.typeBindings = library.typeBindings.filter { $0.value != id }
        library.dayBindings.removeAll { $0.courseId == id }
        saveCourseLibrary(library)
        if let overrides = plan?.courseOverrides, overrides.values.contains(.course(id)) {
            for (day, choice) in overrides where choice == .course(id) { setCourseChoice(nil, on: day) }
        }
    }

    func updateCourse(_ course: SavedCourse) {
        var library = courseLibrary
        guard let index = library.courses.firstIndex(where: { $0.id == course.id }) else { return }
        library.courses[index] = course
        saveCourseLibrary(library)
    }

    func fillAltitude(of courseId: String, using elevating: CourseElevating) async {
        guard let course = courseLibrary.course(courseId), !CourseResolver.hasAltitude(course), course.points.count > 1,
              let points = await elevating.elevation(of: CourseResolver.measured(course)), !Task.isCancelled,
              let current = courseLibrary.course(courseId), current.points == course.points else { return }
        updateCourse(CourseSave.shaped(current, points: points))
    }

    func bindCourse(_ courseId: String?, type: CourseWorkoutType) {
        var library = courseLibrary
        library.typeBindings[type] = courseId
        saveCourseLibrary(library)
    }

    func bindCourse(_ courseId: String?, weekday: Int, type: CourseWorkoutType) {
        var library = courseLibrary
        library.dayBindings.removeAll { $0.weekday == weekday && $0.type == type }
        library.dayBindings.append(CourseDayBinding(weekday: weekday, type: type, courseId: courseId))
        library.dayBindings.sort { ($0.weekday, $0.type.rawValue) < ($1.weekday, $1.type.rawValue) }
        saveCourseLibrary(library)
    }

    func unbindDay(_ binding: CourseDayBinding) {
        var library = courseLibrary
        library.dayBindings.removeAll { $0.id == binding.id }
        saveCourseLibrary(library)
    }

    var planCourseTypes: [CourseWorkoutType] {
        let used = Set((plan?.workouts ?? []).compactMap(CourseResolver.type(of:)))
        let bound = Set(courseLibrary.typeBindings.keys)
        let types = CourseWorkoutType.allCases.filter { used.contains($0) || bound.contains($0) }
        return types.isEmpty ? CourseWorkoutType.allCases : types
    }

    var planCourseDays: [(weekday: Int, type: CourseWorkoutType)] {
        guard let plan else { return [] }
        return WeekStart.current.isoWeekdays.compactMap { weekday in
            guard let kind = plan.structure[weekday] else { return nil }
            let workout = plan.workouts.first { $0.kind == kind && CourseResolver.weekday($0.day) == weekday }
            let type = workout.flatMap(CourseResolver.type(of:)) ?? CourseResolver.type(kind: kind, variant: nil)
            return type.map { (weekday, $0) }
        }
    }
}
