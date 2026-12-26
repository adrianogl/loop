import Foundation
import Insights
import LoopCore
import Storage
import WorkoutAnalysis

extension WorkoutFeedbackContext {
    static func build(analysis: WorkoutAnalysisContext, record: ActivityRecord, records: [ActivityRecord], score: WorkoutScore?) -> WorkoutFeedbackContext {
        WorkoutFeedbackContext(
            score: score,
            previousDay: comparedDay(analysis, records: records),
            temperature: record.runWeather?.temperature,
            day: WorkoutAnalysisContext.day(record)
        )
    }

    private static func comparedDay(_ analysis: WorkoutAnalysisContext, records: [ActivityRecord]) -> Day? {
        guard let comparison = analysis.comparison, let previousId = comparison.occurrences.dropFirst().first,
              let previous = records.first(where: { $0.activityId == previousId }) else { return nil }
        let findings = analysis.assessment.positives.filter { finding in
            finding.kind == .lowerHeartRateThanBefore && finding.blockOrdinal.map { !analysis.blocks[$0].strides } == true
        }
        let isFromPrevious = findings.allSatisfy { finding in
            guard let position = finding.blockOrdinal, let before = finding.facts[FindingFact.beforeHeartRate] else { return false }
            let label = analysis.blocks[position].label
            return comparison.blocks.first { $0.label == label }?.values[previousId]?.heartRate == Int(before)
        }
        return isFromPrevious ? WorkoutAnalysisContext.day(previous) : nil
    }
}
