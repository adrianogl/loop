import Foundation
import GarminAPI
import Metrics

enum CourseSave {
    private typealias C = CourseSaveConstants

    static func track(_ coordinates: [(latitude: Double, longitude: Double, altitude: Double?)]) -> [GarminCoursePoint] {
        let valid = coordinates.filter { $0.latitude.isFinite && $0.longitude.isFinite && !($0.latitude == 0 && $0.longitude == 0) }
        guard valid.count > C.detectionPoints else { return GarminCourses.measured(valid) }
        let step = Double(valid.count - 1) / Double(C.detectionPoints - 1)
        return GarminCourses.measured((0..<C.detectionPoints).map { valid[Int((Double($0) * step).rounded())] })
    }

    static func options(track: [GarminCoursePoint]) -> CourseSaveOptions {
        let detection = RouteMatch.laps(in: route(track))
        guard detection.repeated, detection.similar, let first = detection.laps.first, first.end > first.start else {
            return CourseSaveOptions(track: track, lap: nil, approach: nil, lapCount: 0)
        }
        let approach = detection.approach.map { remeasured(Array(track[$0.start...$0.end])) }
        return CourseSaveOptions(track: track, lap: remeasured(Array(track[first.start...first.end])), approach: approach, lapCount: detection.laps.count)
    }

    static func points(_ options: CourseSaveOptions, span: CourseSpan) -> [GarminCoursePoint] {
        span == .lap ? options.lap ?? options.track : options.track
    }

    static func kind(_ points: [GarminCoursePoint]) -> CourseKind {
        RouteMatch.isLoop(route(points)) ? .loop : .outAndBack
    }

    static func draft(_ options: CourseSaveOptions) -> CourseDraft {
        CourseDraft(kind: kind(points(options, span: options.defaultSpan)), span: options.defaultSpan)
    }

    static func save(
        _ draft: CourseDraft, options: CourseSaveOptions, id: String = UUID().uuidString, create: CourseCreate?
    ) async -> CourseSaveResult {
        await save(course(draft, options: options, id: id), create: create)
    }

    static func save(_ course: SavedCourse, create: CourseCreate?) async -> CourseSaveResult {
        guard let create, let summary = try? await create(course.name, CourseResolver.measured(course)) else { return .appOnly(course) }
        var created = course
        created.garminCourseId = summary.id
        created.origin = .garmin
        return .garmin(created)
    }

    static func course(_ draft: CourseDraft, options: CourseSaveOptions, id: String = UUID().uuidString) -> SavedCourse {
        var course = CourseResolver.saved(
            id: id, name: trimmed(draft.name), garminCourseId: nil, origin: .appOnly, points: points(options, span: draft.span), gain: nil
        )
        course.kind = draft.kind
        return course
    }

    static func drawn(_ points: [GarminCoursePoint], name: String, kind: CourseKind, marks: [CourseMark]) -> SavedCourse {
        shaped(SavedCourse(
            id: UUID().uuidString, name: trimmed(name), garminCourseId: nil, origin: .appOnly, kind: kind, meters: 0, gain: 0, points: [], marks: marks
        ), points: points)
    }

    static func shaped(_ course: SavedCourse, points: [GarminCoursePoint]) -> SavedCourse {
        var shaped = course
        shaped.points = CourseResolver.shaped(points)
        let measured = CourseResolver.measured(shaped)
        shaped.meters = measured.last?.distance ?? 0
        shaped.gain = CourseResolver.climbed(points)
        shaped.marks = CourseMarks.stored(course.marks, on: measured, kind: course.kind)
        return shaped
    }

    static func isNamed(_ name: String) -> Bool {
        !trimmed(name).isEmpty
    }

    static func added(_ course: SavedCourse, binding: CourseWorkoutType?, to library: CourseLibrary) -> CourseLibrary {
        var library = library
        library.courses.append(course)
        return binding.map { CourseBindings.added(course.id, type: $0, to: library) } ?? library
    }

    static func matching(_ track: [GarminCoursePoint], library: CourseLibrary) -> SavedCourse? {
        guard track.count > 1 else { return nil }
        let options = options(track: track)
        let candidates = [track, options.lap].compactMap { $0 }.map(route)
        return library.courses.first { course in
            let saved = course.points.map { RoutePoint(lat: $0.lat, lon: $0.lon, altitude: $0.alt) }
            return candidates.contains { RouteMatch.matches(route: $0, course: saved) }
        }
    }

    static func joinCandidates(_ course: SavedCourse, summaries: [GarminCourseSummary], taken: Set<Int64>) -> [GarminCourseSummary] {
        summaries.filter { summary in
            guard !taken.contains(summary.id) else { return false }
            guard let meters = summary.meters, course.meters > 0 else { return true }
            return abs(meters - course.meters) <= C.joinLengthShare * course.meters
        }
    }

    static func joins(_ course: SavedCourse, garmin points: [GarminCoursePoint]) -> Bool {
        let saved = course.points.map { RoutePoint(lat: $0.lat, lon: $0.lon, altitude: $0.alt) }
        return RouteMatch.matches(route: saved, course: route(points))
    }

    static func joined(_ library: CourseLibrary, courseId: String, garminCourseId: Int64) -> CourseLibrary {
        var library = library
        guard let index = library.courses.firstIndex(where: { $0.id == courseId && $0.origin == .appOnly }),
              !library.courses.contains(where: { $0.garminCourseId == garminCourseId }) else { return library }
        library.courses[index].garminCourseId = garminCourseId
        library.courses[index].origin = .garmin
        return library
    }

    static func gpx(_ course: SavedCourse) -> CourseGPXFile {
        CourseGPXFile(name: course.name, data: GarminCourses.gpxData(name: course.name, points: CourseResolver.measured(course)))
    }

    private static func trimmed(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func route(_ points: [GarminCoursePoint]) -> [RoutePoint] {
        points.map { RoutePoint(lat: $0.latitude, lon: $0.longitude, altitude: $0.altitude) }
    }

    private static func remeasured(_ points: [GarminCoursePoint]) -> [GarminCoursePoint] {
        GarminCourses.measured(points.map { ($0.latitude, $0.longitude, $0.altitude) })
    }
}
