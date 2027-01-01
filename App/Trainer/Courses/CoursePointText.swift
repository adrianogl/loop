import Foundation
import Metrics

enum CoursePointText {
    private typealias C = CourseRouteTextConstants

    static let wholeWay = "Da largada à chegada."
    static let startToFinish = "Largue no ponto verde e termine na bandeira."
    static let start = "Largue no ponto verde."

    static func headline(_ way: CourseLeg, in route: CourseRoute) -> String {
        isShort(route) ? "Pare no km \(CourseText.shortKilometers(way.meters))." : wholeWay
    }

    static func detail(_ way: CourseLeg, in route: CourseRoute) -> String {
        if isShort(route) { return "\(start) \(missing(route.finishGap)) para a chegada." }
        return overrun(way).map { "\(start) O treino acaba \($0) m depois da chegada." } ?? startToFinish
    }

    private static func isShort(_ route: CourseRoute) -> Bool {
        route.finishGap >= C.minimumFinishOffsetMeters
    }

    private static func overrun(_ leg: CourseLeg) -> Int? {
        let overrun = leg.meters - abs(leg.to - leg.from)
        return overrun >= C.minimumFinishOffsetMeters ? CourseRouteText.tens(overrun) : nil
    }

    private static func missing(_ meters: Double) -> String {
        let text = distance(meters)
        return (text.hasPrefix("1 ") ? "Falta " : "Faltam ") + text
    }

    private static func distance(_ meters: Double) -> String {
        CourseRouteText.tens(meters) < C.shortLeftoverMeters ? "\(CourseRouteText.tens(meters)) m" : "\(CourseText.shortKilometers(meters)) km"
    }
}
