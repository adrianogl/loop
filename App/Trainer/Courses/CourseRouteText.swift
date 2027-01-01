import Foundation
import Metrics

enum CourseRouteText {
    private typealias C = CourseRouteTextConstants

    static let sameSpot = "Largue no ponto verde e termine no mesmo lugar."
    static let endsAtStart = "Termina na largada."
    static let turnsAtBothEnds = "Vire na ponta e na largada. Termina onde largou."
    static let climbTitle = "Subida no treino"

    static func headline(_ resolved: ResolvedCourse) -> String {
        if resolved.hill != nil { return CourseHillText.headline(resolved) }
        let route = resolved.route
        if let way = wholeWay(resolved) { return CoursePointText.headline(way, in: route) }
        let rounds = rounds(resolved)
        if rounds > 0 { return roundsText(rounds, kind: resolved.course.kind) + leftoverText(resolved) + "." }
        guard !route.turns.isEmpty else { return "" }
        return "Vire \(turnList(route.turns))."
    }

    static func detail(_ resolved: ResolvedCourse) -> String {
        if let plan = resolved.hill { return CourseHillText.detail(plan) }
        guard !resolved.route.legs.isEmpty else { return "" }
        if let way = wholeWay(resolved) { return CoursePointText.detail(way, in: resolved.route) }
        return finish(resolved.route) ?? turnDetail(resolved) ?? sameSpot
    }

    static func line(_ resolved: ResolvedCourse) -> String {
        let headline = headline(resolved)
        guard let first = headline.first else { return resolved.course.name }
        return resolved.course.name + CourseText.separator + first.lowercased() + headline.dropFirst().dropLast()
    }

    static func caption(_ resolved: ResolvedCourse) -> String {
        CourseText.source(resolved.source, options: resolved.options) + CourseText.separator + size(resolved)
    }

    static func climb(_ meters: Double) -> String {
        "↑ \(Int(meters.rounded())) m"
    }

    static func altitudeTitle(variation: Double) -> String {
        "Altimetria do treino · \(Int(variation.rounded())) m de variação"
    }

    static func mapLabel(_ resolved: ResolvedCourse) -> String {
        joined("Mapa do percurso.", spoken(resolved))
    }

    static func altitudeLabel(_ resolved: ResolvedCourse, variation: Double, climb: Double) -> String {
        let stretch = resolved.hill.map { CourseHillText.stretch(outside: $0.outside != nil) } ?? "do treino"
        return joined(
            "Altimetria \(stretch), com \(Int(variation.rounded())) m de variação e \(Int(climb.rounded())) m de subida.", spoken(resolved),
            resolved.fast.map(CourseFastText.spoken) ?? ""
        )
    }

    static func fact(_ resolved: ResolvedCourse) -> String {
        let course = "Percurso do dia: \(resolved.course.name), \(CourseText.kindName(resolved.course.kind).lowercased()) de \(CourseText.nominal(resolved.course))."
        let turnsBack = resolved.hill == nil && resolved.course.kind == .loop && rounds(resolved) == 0
        let headline = headline(resolved)
        let route = turnsBack && !headline.isEmpty ? headline.dropLast() + " e volte pelo mesmo caminho." : headline
        return joined(course, route, ending(resolved))
    }

    private static func spoken(_ resolved: ResolvedCourse) -> String {
        joined(headline(resolved), ending(resolved))
    }

    private static func ending(_ resolved: ResolvedCourse) -> String {
        let detail = detail(resolved)
        return detail == sameSpot ? endsAtStart : detail
    }

    private static func size(_ resolved: ResolvedCourse) -> String {
        let nominal = CourseRounding.nominalMeters(CourseResolver.roundMeters(resolved.course))
        let text = CourseText.nominal(resolved.course)
        guard resolved.hill == nil, let workout = resolved.route.legs.last?.endMeters, workout < nominal - C.sizeSlackMeters else { return text }
        return "\(CourseText.shortKilometers(workout)) de \(text)"
    }

    private static func rounds(_ resolved: ResolvedCourse) -> Int {
        let route = resolved.route
        switch resolved.course.kind {
        case .loop: return route.legs.filter { $0.role == .lap }.count
        case .outAndBack, .pointToPoint:
            guard route.turns.count > C.maximumListedTurns else { return 0 }
            return route.turns.count - (hasPartialRound(route) ? 1 : 0)
        }
    }

    private static func wholeWay(_ resolved: ResolvedCourse) -> CourseLeg? {
        resolved.course.kind == .pointToPoint && resolved.route.legs.count == 1 ? resolved.route.legs.first : nil
    }

    private static func hasPartialRound(_ route: CourseRoute) -> Bool {
        guard let last = route.legs.last(where: { $0.role == .out }) else { return false }
        return last.to < route.reach
    }

    private static func roundsText(_ rounds: Int, kind: CourseKind) -> String {
        switch kind {
        case .loop: rounds == 1 ? "Uma volta" : "\(rounds) voltas"
        case .outAndBack, .pointToPoint: "\(rounds) idas e voltas"
        }
    }

    private static func leftoverText(_ resolved: ResolvedCourse) -> String {
        guard let leftover = leftoverMeters(resolved.route) else { return "" }
        return " e mais " + (isShort(leftover) ? "\(tens(leftover)) m" : "\(CourseText.shortKilometers(leftover)) km")
    }

    private static func leftoverMeters(_ route: CourseRoute) -> Double? {
        guard hasPartialRound(route) else { return nil }
        return route.legs.last { $0.role == .out }.map { $0.meters * 2 }
    }

    private static func isShort(_ leftover: Double) -> Bool {
        tens(leftover) < C.shortLeftoverMeters
    }

    private static func turnDetail(_ resolved: ResolvedCourse) -> String? {
        let rounds = rounds(resolved)
        guard rounds > 0, let turn = resolved.route.turns.last else { return nil }
        guard let leftover = leftoverMeters(resolved.route) else { return turnsAtBothEnds }
        let after = switch resolved.course.kind {
        case .loop: rounds == 1 ? "Depois da volta" : "Depois das voltas"
        case .outAndBack, .pointToPoint: "Depois"
        }
        let turning = isShort(leftover) ? "siga \(tens(Double(tens(leftover)) / 2)) m e volte" : "vire \(turnList([turn]))"
        return "\(after), \(turning). \(endsAtStart)"
    }

    private static func finish(_ route: CourseRoute) -> String? {
        if route.finishGap >= C.minimumFinishOffsetMeters { return "O treino acaba \(tens(route.finishGap)) m antes da largada." }
        guard let last = route.legs.last else { return nil }
        let overrun = last.meters - abs(last.to - last.from)
        return overrun >= C.minimumFinishOffsetMeters ? "O treino acaba \(tens(overrun)) m depois da largada." : nil
    }

    static func tens(_ meters: Double) -> Int {
        Int((meters / C.finishOffsetStep).rounded() * C.finishOffsetStep)
    }

    static func turnList(_ turns: [Double]) -> String {
        let names = turns.map { "no km \(CourseText.shortKilometers($0))" }
        guard let last = names.last, names.count > 1 else { return names.first ?? "" }
        return names.dropLast().joined(separator: ", ") + " e " + last
    }

    private static func joined(_ parts: String...) -> String {
        parts.filter { !$0.isEmpty }.joined(separator: " ")
    }
}
