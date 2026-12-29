import Foundation
import Metrics

enum CoursePointText {
    private typealias C = CourseRouteTextConstants

    static let wholeWay = "Da largada à chegada."
    static let startToFinish = "Largue no ponto verde e termine na bandeira."
    static let start = "Largue no ponto verde."
    static let backToStart = "Vá até a chegada e volte à largada."
    static let turnsAtBothEnds = "Vire na chegada e na largada."
    static let endsAtFinish = "Termina na chegada."
    static let endsAtStart = "Termina na largada."

    static func headline(_ route: CourseRoute) -> String {
        guard let first = route.legs.first else { return "" }
        guard route.legs.count > 1 else {
            return isShort(route) ? "Pare no km \(CourseText.shortKilometers(first.meters))." : wholeWay
        }
        guard route.turns.count > C.maximumListedTurns else { return "Vire \(CourseRouteText.turnList(route.turns))." }
        let extra = route.legs.count.isMultiple(of: 2) ? "" : " e mais \(distance(route.legs[route.legs.count - 1].meters))"
        return "\(route.legs.count / 2) idas e voltas\(extra)."
    }

    static func detail(_ route: CourseRoute) -> String {
        guard let last = route.legs.last else { return "" }
        switch route.legs.count {
        case 1:
            if isShort(route) { return "\(start) \(missing(route.finishGap)) para a chegada." }
            return overrun(last).map { "\(start) O treino acaba \($0) m depois da chegada." } ?? startToFinish
        case 2:
            if isPartial(last, in: route) { return "Vá até a chegada e volte \(distance(partial(last))) pelo mesmo caminho." }
            return overrun(last).map { "\(backToStart) O treino acaba \($0) m depois da largada." } ?? backToStart
        default:
            return "\(turnsAtBothEnds) \(ending(last, in: route))"
        }
    }

    private static func ending(_ last: CourseLeg, in route: CourseRoute) -> String {
        if let overrun = overrun(last) {
            return "O treino acaba \(overrun) m depois da \(last.role == .back ? "largada" : "chegada")."
        }
        guard isPartial(last, in: route) else { return last.role == .back ? endsAtStart : endsAtFinish }
        let covered = distance(partial(last))
        return last.role == .back ? "No último retorno, volte só \(covered)." : "Na última ida, pare depois de \(covered)."
    }

    private static func isShort(_ route: CourseRoute) -> Bool {
        route.finishGap >= C.minimumFinishOffsetMeters
    }

    private static func isPartial(_ leg: CourseLeg, in route: CourseRoute) -> Bool {
        (leg.role == .back ? leg.to : route.reach - leg.to) >= C.minimumFinishOffsetMeters
    }

    private static func partial(_ leg: CourseLeg) -> Double {
        abs(leg.to - leg.from)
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
