import Foundation
import Insights

enum CoursePointsBuilder {
    private typealias C = CoursePointsConstants

    static func climbs(_ profile: [GPXPoint]) -> [CourseClimb] {
        guard profile.count >= 2 else { return [] }
        var climbs: [CourseClimb] = []
        var start: GPXPoint?
        var previous = profile[0]
        func close(at end: GPXPoint) {
            guard let begin = start, end.distance - begin.distance >= C.minimumClimbMeters, end.altitude > begin.altitude else { return }
            climbs.append(CourseClimb(startKm: begin.distance / 1_000, endKm: end.distance / 1_000, gain: end.altitude - begin.altitude))
        }
        for point in profile.dropFirst() {
            let run = point.distance - previous.distance
            let grade = run > 0 ? (point.altitude - previous.altitude) / run : 0
            if grade >= C.minimumGrade {
                if start == nil { start = previous }
            } else if start != nil {
                close(at: previous)
                start = nil
            }
            previous = point
        }
        if start != nil { close(at: previous) }
        return climbs
    }

    static func gels(distance: Double, targetSeconds: Double?, gramsPerGel: Int) -> [Double] {
        guard let targetSeconds else { return [] }
        let input = GelPlanInput(meters: distance, seconds: targetSeconds, isLong: false, gramsPerGel: gramsPerGel)
        return GelPlanner.plan(input)?.gels.map(\.km) ?? []
    }

    static func water(_ text: String) -> [Double] {
        text.split(separator: Character(C.separator)).compactMap { Double($0.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) }.sorted()
    }
}
