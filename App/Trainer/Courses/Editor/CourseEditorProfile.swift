import GarminAPI
import Metrics

extension CourseEditorProfile {
    init?(_ points: [GarminCoursePoint], kind: CourseKind) {
        guard points.count > 1, points.contains(where: { $0.altitude != nil }) else { return nil }
        let course = SavedCourse(
            id: "", name: "", garminCourseId: nil, origin: .appOnly, kind: kind, meters: points.last?.distance ?? 0,
            gain: CourseResolver.climbed(points), points: points.map { CoursePoint(lat: $0.latitude, lon: $0.longitude, alt: $0.altitude) }
        )
        let meters = CourseResolver.roundMeters(course)
        let drawing = CourseRouteDrawing(ResolvedCourse(course: course, source: .override, route: CourseResolver.route(course, meters: meters)))
        self.init(gain: CourseResolver.roundGain(course), points: drawing.chartProfile, turns: drawing.turns, meters: meters)
    }
}
