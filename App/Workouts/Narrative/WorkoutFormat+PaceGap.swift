import WorkoutAnalysis

extension WorkoutFormat {
    static func paceGap(_ gap: Int) -> String {
        abs(gap) < DetailedNarrativeFallbackConstants.secondsPerMinute ? "\(abs(gap)) s/km" : clock(Double(abs(gap))) + "/km"
    }
}
