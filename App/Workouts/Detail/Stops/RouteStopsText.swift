import WorkoutAnalysis

enum RouteStopsText {
    private typealias C = RouteStopsConstants

    static func summary(_ stops: [WorkoutStop]) -> String? {
        guard !stops.isEmpty else { return nil }
        let total = WorkoutFormat.clock(stops.reduce(0) { $0 + $1.seconds })
        return stops.count == 1 ? String(format: C.summaryOneFormat, total) : String(format: C.summaryFormat, stops.count, total)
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
