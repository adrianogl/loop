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
        let library = courseLibrary
        let choice = plan?.courseOverrides[workout.day]
        if let cached = courseResolutions[workout.day], cached.workout == workout, cached.choice == choice { return cached.resolved }
        let resolved = CourseResolver.resolve(workout, library: library, overrides: plan?.courseOverrides ?? [:])
        courseResolutions[workout.day] = CourseResolution(workout: workout, choice: choice, resolved: resolved)
        return resolved
    }

    func lacksHill(_ workout: TrainerWorkout) -> Bool {
        CourseResolver.lacksHill(workout, library: courseLibrary, overrides: plan?.courseOverrides ?? [:])
    }

    func hillNeed(_ type: CourseWorkoutType) -> CourseHillNeed? {
        let standard: CourseHillNeed
        switch type {
        case .hills: standard = CourseLibraryConstants.hillNeed
        case .hillRun: standard = CourseLibraryConstants.hillRunNeed
        case .long, .mediumLong, .easy, .optionalEasy, .threshold, .vo2max: return nil
        }
        let next = plan?.workouts.first { $0.day >= currentDay && CourseResolver.type(of: $0) == type }
        return next.flatMap(TrainerEngine.hillNeed(of:)) ?? standard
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
        saveCourseLibrary(CourseBindings.removed(id, from: courseLibrary))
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

    func toggleCourse(_ courseId: String, type: CourseWorkoutType) {
        saveCourseLibrary(CourseBindings.toggled(courseId, type: type, in: courseLibrary))
    }

    func toggleCourse(_ courseId: String, weekday: Int, type: CourseWorkoutType) {
        saveCourseLibrary(CourseBindings.toggled(courseId, weekday: weekday, type: type, in: courseLibrary))
    }

    func bindNoCourse(weekday: Int, type: CourseWorkoutType) {
        saveCourseLibrary(CourseBindings.bound([], weekday: weekday, type: type, in: courseLibrary))
    }

    func unbindDay(weekday: Int, type: CourseWorkoutType) {
        saveCourseLibrary(CourseBindings.unbound(weekday: weekday, type: type, in: courseLibrary))
    }

    func courseOptions(on day: Day) -> CourseBindingOptions? {
        visibleRow(for: day.iso).flatMap { CourseResolver.options(for: $0.workout, library: courseLibrary) }
    }

    var planCourseDays: [(weekday: Int, type: CourseWorkoutType)] {
        guard let plan else { return [] }
        return WeekStart.current.isoWeekdays.flatMap { weekday -> [(weekday: Int, type: CourseWorkoutType)] in
            guard let kind = plan.structure[weekday] else { return [] }
            let found = plan.workouts.filter { $0.kind == kind && CourseResolver.weekday($0.day) == weekday }.compactMap(CourseResolver.type(of:))
            let types = found.isEmpty ? [CourseResolver.type(kind: kind, variant: nil)].compactMap { $0 } : found
            return CourseWorkoutType.allCases.filter(types.contains).map { (weekday, $0) }
        }
    }
}
