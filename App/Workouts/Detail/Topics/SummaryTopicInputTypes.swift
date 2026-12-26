import WorkoutAnalysis

struct SummaryTopicInput {
    let summary: WorkoutAnalysisSummary
    let sections: [WorkoutSection]
    var aboveExpected: [AboveExpectedSignal] = []
    var doneMeters: Double?
    var plannedMeters: Double?
    var temperature: Double?
    var averagePace: Double?
    var averageHeartRate: Int?
}

struct SummaryTopicList: Equatable {
    let topics: [SummaryTopic]
    let more: [SummaryTopic]
}
