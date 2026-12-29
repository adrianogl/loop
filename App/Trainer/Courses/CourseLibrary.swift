import Foundation
import GarminAPI
import Insights
import Metrics
import LoopCore

enum CourseResolver {
    private typealias C = CourseLibraryConstants

    static func type(of workout: TrainerWorkout) -> CourseWorkoutType? {
        type(kind: workout.kind, variant: workout.variant)
    }

    static func type(kind: TrainerDayKind, variant: TrainerVariant?) -> CourseWorkoutType? {
        switch kind {
        case .long: .long
        case .easy:
            switch variant {
            case .mediumLong: .mediumLong
            case .hillSprints: .hillRun
            default: .easy
            }
        case .optionalEasy: .optionalEasy
        case .threshold: .threshold
        case .vo2max: variant == .hills ? .hills : .vo2max
        case .off, .race: nil
        }
    }

    static func weekday(_ day: Day) -> Int {
        day.isoWeekday
    }

    static func resolve(_ workout: TrainerWorkout, library: CourseLibrary, overrides: [Day: CourseChoice]) -> ResolvedCourse? {
        guard type(of: workout) != nil else { return nil }
        if let choice = overrides[workout.day] {
            return library.course(choice.courseId).map { resolved($0, workout: workout, source: .override) }
        }
        guard let options = options(for: workout, library: library), let course = options.picked else { return nil }
        return resolved(course, workout: workout, source: options.source, options: options.courses.count, usesHill: options.reason == .nearestHill)
    }

    static func resolved(
        _ course: SavedCourse, workout: TrainerWorkout, source: CourseSource, options: Int = 1, usesHill: Bool = true
    ) -> ResolvedCourse {
        if usesHill, let need = TrainerEngine.hillNeed(of: workout), let hill = hill(course, need: need) {
            if hill.approachOutside {
                let outside = CourseOutsidePart(meters: need.approachMeters, isWarmup: type(of: workout) == .hills)
                return ResolvedCourse(
                    course: course, source: source, route: CourseRoute(legs: [], finishGap: hill.footMeters), options: options,
                    hill: CourseHillPlan(hill: hill, repeats: need.repeats, outside: outside)
                )
            }
            if let route = CourseRoute.toHill(
                kind: course.kind, courseMeters: measured(course).last?.distance ?? 0, approachMeters: need.approachMeters, footMeters: hill.footMeters
            ) {
                return ResolvedCourse(course: course, source: source, route: route, options: options, hill: CourseHillPlan(hill: hill, repeats: need.repeats))
            }
        }
        let route = route(course, meters: workout.totalMeters)
        return ResolvedCourse(course: course, source: source, route: route, options: options, fast: fastPart(course, workout: workout, route: route))
    }

    static func options(for workout: TrainerWorkout, library: CourseLibrary) -> CourseBindingOptions? {
        guard let type = type(of: workout) else { return nil }
        let bound = binding(type, on: workout.day, library: library)
        if let need = TrainerEngine.hillNeed(of: workout) {
            return CourseBindingOptions(source: bound.source, courses: bound.courses, picked: nearestHill(bound.courses, need: need), reason: .nearestHill)
        }
        if let flattest = flattest(bound.courses, for: workout) {
            return CourseBindingOptions(source: bound.source, courses: bound.courses, picked: flattest, reason: .flattest)
        }
        return CourseBindingOptions(source: bound.source, courses: bound.courses, picked: closest(bound.courses, to: workout.totalMeters))
    }

    static func lacksHill(_ workout: TrainerWorkout, library: CourseLibrary, overrides: [Day: CourseChoice]) -> Bool {
        guard overrides[workout.day] == nil, let options = options(for: workout, library: library) else { return false }
        return options.reason == .nearestHill && !options.courses.isEmpty && options.picked == nil
    }

    static func hill(_ course: SavedCourse, need: CourseHillNeed) -> CourseHill? {
        CourseSegments.hill(profile: profile(course), kind: course.kind, hillMeters: need.hillMeters, approachMeters: need.approachMeters)
    }

    private static func binding(_ type: CourseWorkoutType, on day: Day, library: CourseLibrary) -> (source: CourseSource, courses: [SavedCourse]) {
        if let binding = library.dayBinding(weekday: weekday(day), type: type) {
            return (.day(binding), library.courses(binding.courseIds))
        }
        return (.type(type), library.courses(library.typeBindings[type] ?? []))
    }

    private static func nearestHill(_ courses: [SavedCourse], need: CourseHillNeed) -> SavedCourse? {
        let ranked = courses.enumerated().compactMap { index, course in
            hill(course, need: need).map { hill in
                (course: course, rank: (hill.isIdeal ? 0 : 1, rounded(hill.footMeters), hill.approachOutside ? 1 : 0, index))
            }
        }
        return ranked.min { $0.rank < $1.rank }?.course
    }

    private static func flattest(_ courses: [SavedCourse], for workout: TrainerWorkout) -> SavedCourse? {
        let stretches = TrainerEngine.fastStretches(of: workout)
        guard courses.count > 1, !stretches.isEmpty else { return nil }
        let ranked = courses.enumerated().compactMap { index, course in
            unevenMeters(course, route: route(course, meters: workout.totalMeters), stretches: stretches).map { uneven in
                (course: course, rank: (rounded(uneven), abs(roundMeters(course) - workout.totalMeters), index))
            }
        }
        return ranked.min { $0.rank < $1.rank }?.course
    }

    private static func fastPart(_ course: SavedCourse, workout: TrainerWorkout, route: CourseRoute) -> CourseFastPart? {
        let stretches = TrainerEngine.fastStretches(of: workout)
        guard let first = stretches.first, let last = stretches.last,
              let uneven = unevenMeters(course, route: route, stretches: stretches) else { return nil }
        let meters = stretches.reduce(0) { $0 + $1.meters }
        return CourseFastPart(
            startMeters: first.startMeters, endMeters: last.startMeters + last.meters, unevenMeters: uneven,
            isFlat: uneven <= meters * CourseSegmentsConstants.flatToleranceShare, isStrides: workout.kind == .easy
        )
    }

    private static func unevenMeters(_ course: SavedCourse, route: CourseRoute, stretches: [CourseStretchRange]) -> Double? {
        guard !route.legs.isEmpty else { return nil }
        return CourseSegments.unevenMeters(profile: profile(course), route: route, stretches: stretches)
    }

    private static func rounded(_ meters: Double) -> Int {
        Int((meters / C.pickStepMeters).rounded())
    }

    static func closest(_ courses: [SavedCourse], to meters: Double) -> SavedCourse? {
        guard courses.count > 1 else { return courses.first }
        var best: (course: SavedCourse, gap: Double)?
        for course in courses {
            let gap = abs(roundMeters(course) - meters)
            if best.map({ gap < $0.gap }) ?? true { best = (course, gap) }
        }
        return best?.course
    }

    static func route(_ course: SavedCourse, meters: Double) -> CourseRoute {
        CourseRoute.plan(kind: course.kind, courseMeters: measured(course).last?.distance ?? 0, workoutMeters: meters)
    }

    static func roundMeters(_ course: SavedCourse) -> Double {
        let meters = course.points.count > 1 ? measured(course).last?.distance ?? course.meters : course.meters
        return course.kind == .outAndBack ? meters * 2 : meters
    }

    static func roundGain(_ course: SavedCourse) -> Double {
        let altitudes = course.points.compactMap(\.alt)
        guard course.kind == .outAndBack, let first = altitudes.first, let last = altitudes.last else { return course.gain }
        return max(course.gain * 2 - (last - first), course.gain)
    }

    static func profile(_ course: SavedCourse) -> [(distance: Double, altitude: Double)] {
        profile(measured(course))
    }

    private static func profile(_ points: [GarminCoursePoint]) -> [(distance: Double, altitude: Double)] {
        var profile = points.compactMap { point in point.altitude.map { (distance: point.distance, altitude: $0) } }
        guard let first = profile.first, let last = profile.last, let start = points.first?.distance, let end = points.last?.distance else { return [] }
        if start < first.distance { profile.insert((start, first.altitude), at: 0) }
        if end > last.distance { profile.append((end, last.altitude)) }
        return profile
    }

    static func measured(_ course: SavedCourse) -> [GarminCoursePoint] {
        GarminCourses.measured(course.points.map { ($0.lat, $0.lon, $0.alt) })
    }

    static func coursed(_ workout: TrainerWorkout, _ resolved: ResolvedCourse?) -> TrainerWorkout {
        guard let resolved else { return workout }
        let profile = profile(resolved.course)
        guard profile.count > 1 else { return workout }
        if let plan = resolved.hill {
            return TrainerEngine.coursed(workout, profile: profile, kind: resolved.course.kind, hill: plan.hill)
        }
        return TrainerEngine.coursed(workout, profile: profile, kind: resolved.course.kind)
    }

    static func segments(_ course: SavedCourse) -> [CourseSegment] {
        segments(points: measured(course))
    }

    static func segments(points: [GarminCoursePoint]) -> [CourseSegment] {
        let profile = profile(points)
        guard let last = profile.last?.distance, last > 0 else { return [] }
        return CourseSegments.segments(profile: profile, kind: .loop, meters: last)
    }

    static func reduced(_ points: [GarminCoursePoint]) -> [CoursePoint] {
        guard points.count > C.maximumPoints else { return points.map(point) }
        let step = Double(points.count - 1) / Double(C.maximumPoints - 1)
        return (0..<C.maximumPoints).map { point(points[Int((Double($0) * step).rounded())]) }
    }

    static func shaped(_ points: [GarminCoursePoint]) -> [CoursePoint] {
        CourseReduction.indices(points.map(CourseAltitudeSource.routePoint), limit: C.maximumPoints).map { point(points[$0]) }
    }

    static func hasAltitude(_ course: SavedCourse) -> Bool {
        course.points.contains { $0.alt != nil }
    }

    static func knownGain(_ course: SavedCourse) -> Double? {
        hasAltitude(course) || course.gain > 0 ? roundGain(course) : nil
    }

    static func saved(id: String, name: String, garminCourseId: Int64?, origin: CourseOrigin, points: [GarminCoursePoint], gain: Double?) -> SavedCourse {
        let meters = points.last?.distance ?? 0
        return SavedCourse(
            id: id, name: name, garminCourseId: garminCourseId, origin: origin, kind: kind(points), meters: meters,
            gain: gain ?? climbed(points), points: reduced(points)
        )
    }

    static func kind(_ points: [GarminCoursePoint]) -> CourseKind {
        guard let first = points.first, let last = points.last, points.count > 1 else { return .loop }
        let gap = GarminCourses.measured([(first.latitude, first.longitude, nil), (last.latitude, last.longitude, nil)]).last?.distance ?? 0
        return gap <= C.loopClosingMeters ? .loop : .outAndBack
    }

    static func climbed(_ points: [GarminCoursePoint]) -> Double {
        let altitudes = points.compactMap(\.altitude)
        return zip(altitudes, altitudes.dropFirst()).reduce(0.0) { $0 + max($1.1 - $1.0, 0) }
    }

    static func bindingLabels(_ course: SavedCourse, library: CourseLibrary) -> [String] {
        let types = CourseWorkoutType.allCases.filter { library.typeBindings[$0]?.contains(course.id) == true }.map(CourseText.typeName)
        let days = library.dayBindings.filter { $0.courseIds.contains(course.id) }.map(CourseText.dayBindingShort)
        return types + days
    }

    private static func point(_ point: GarminCoursePoint) -> CoursePoint {
        CoursePoint(lat: point.latitude, lon: point.longitude, alt: point.altitude)
    }
}
