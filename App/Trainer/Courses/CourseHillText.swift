import Foundation
import Metrics

enum CourseHillText {
    private typealias C = CourseRouteTextConstants

    static let laneTitle = "Subida do treino"
    static let atStart = "A subida começa na largada."
    static let steepNote = "mais forte que o ideal, de 4% a 6%"
    static let warmupOutside = "Aqueça fora do percurso."
    static let runOutside = "Faça a rodagem fora do percurso."
    static let outsideStep = "fora do percurso, no plano"

    static func headline(_ resolved: ResolvedCourse) -> String {
        if let outside = resolved.hill?.outside { return outside.isWarmup ? warmupOutside : runOutside }
        let route = resolved.route
        let approach = approach(route)
        let ending = approach.turn.map { "vire \(CourseRouteText.turnList([$0])) e volte até a subida." } ?? "siga até a subida."
        let rounds = rounds(approach.lead, kind: resolved.course.kind)
        guard !rounds.isEmpty else { return ending.prefix(1).uppercased() + ending.dropFirst() }
        return "\(rounds), depois \(ending)"
    }

    static func detail(_ plan: CourseHillPlan) -> String {
        if let outside = plan.outside {
            return "Ele não tem trecho plano suficiente. Corra \(CourseText.shortKilometers(outside.meters)) km no plano e termine no ponto verde, onde a subida começa. Faça as \(plan.repeats) ali."
        }
        return "\(start(plan.hill)) Faça as \(plan.repeats) ali. O treino termina no mesmo lugar."
    }

    static func value(_ hill: CourseHill) -> String {
        "\(Int(hill.meters.rounded())) m a \(CourseText.percent(hill.grade))"
    }

    static func note(_ hill: CourseHill) -> String? {
        hill.isIdeal ? nil : steepNote
    }

    static func altitudeTitle(variation: Double, outside: Bool = false) -> String {
        "Altimetria \(stretch(outside: outside)) · \(Int(variation.rounded())) m de variação"
    }

    static func stretch(outside: Bool) -> String {
        outside ? "do percurso" : "até a subida"
    }

    static func outsideSegment(meters: Double) -> String {
        meters > 0 ? "\(CourseText.kilometers(meters)) · \(outsideStep)" : outsideStep
    }

    private static func start(_ hill: CourseHill) -> String {
        guard hill.footMeters >= C.minimumFinishOffsetMeters else { return atStart }
        let meters = CourseRouteText.tens(hill.footMeters)
        let distance = meters < C.shortLeftoverMeters ? "\(meters) m" : "\(CourseText.shortKilometers(hill.footMeters)) km"
        return "A subida começa a \(distance) da largada."
    }

    private static func approach(_ route: CourseRoute) -> (lead: [CourseLeg], turn: Double?) {
        guard let last = route.legs.last, last.role != .lap else { return (route.legs, nil) }
        guard last.role == .back else { return (Array(route.legs.dropLast()), nil) }
        return (Array(route.legs.dropLast(2)), last.startMeters)
    }

    private static func rounds(_ lead: [CourseLeg], kind: CourseKind) -> String {
        let count = kind == .loop ? lead.count : lead.count / 2
        switch (count, kind) {
        case (0, _): return ""
        case (1, .loop): return "Uma volta"
        case (_, .loop): return "\(count) voltas"
        case (1, _): return "Uma ida e volta"
        default: return "\(count) idas e voltas"
        }
    }
}
