import WorkoutAnalysis

enum RouteStopsText {
    private typealias C = RouteStopsConstants

    static func summary(_ stops: [WorkoutStop]) -> String? {
        guard !stops.isEmpty else { return nil }
        let total = total(stops)
        return stops.count == 1 ? String(format: C.summaryOneFormat, total) : String(format: C.summaryFormat, stops.count, total)
    }

    static func rests(_ stops: [WorkoutStop]) -> [WorkoutStop] {
        stops.filter { $0.reason == .plannedRest }
    }

    static func unplanned(_ stops: [WorkoutStop]) -> [WorkoutStop] {
        stops.filter { $0.reason != .plannedRest }
    }

    static func restTitle(_ rests: [WorkoutStop]) -> String {
        rests.count == 1 ? C.restOne : String(format: C.restFormat, rests.count)
    }

    static func unplannedText(_ stops: [WorkoutStop]) -> String {
        switch stops.count {
        case 0: C.noUnplanned
        case 1: C.unplannedOne
        default: String(format: C.unplannedFormat, stops.count)
        }
    }

    static func total(_ stops: [WorkoutStop]) -> String {
        WorkoutFormat.clock(stops.reduce(0) { $0 + $1.seconds })
    }

    static func kilometer(_ stop: WorkoutStop) -> String {
        String(format: C.kilometerFormat, TodayText.decimal(stop.startMeters / WorkoutConstants.metersPerKilometer, fractionDigits: 1))
    }

    static func reason(_ stop: WorkoutStop) -> String {
        C.reasons[stop.reason] ?? ""
    }

    static func more(_ hidden: Int) -> String {
        hidden == 1 ? C.moreOne : String(format: C.moreFormat, hidden)
    }

    static func pinLabels(_ stops: [WorkoutStop]) -> [String] {
        stops.enumerated().map { index, stop in (index == 0 ? "" : C.pinSeparator) + "\(stop.number)" }
    }

    static func map(_ stops: [WorkoutStop]) -> String {
        summary(stops).map { String(format: C.mapAccessibilityFormat, $0) } ?? C.mapAccessibility
    }
}
