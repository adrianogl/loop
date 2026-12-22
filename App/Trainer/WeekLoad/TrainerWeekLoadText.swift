import CoreGraphics
import Insights
import WorkoutAnalysis

enum TrainerWeekLoadText {
    private typealias C = TrainerWeekLoadConstants

    static func block(difficulty: TrainerWeekDifficulty?, doneKilometers: Double, plannedKilometers: Double?, showsAverage: Bool) -> TrainerWeekLoadData {
        let planned = plannedKilometers.flatMap { $0 > 0 ? $0 : nil }
        return TrainerWeekLoadData(
            score: difficulty?.score,
            average: showsAverage ? difficulty?.average : nil,
            planned: difficulty?.plannedScore,
            kilometers: doneKilometers > 0 || planned != nil ? kilometers(doneKilometers) : nil,
            plannedKilometers: planned.map(kilometers)
        )
    }

    static func volumeSuffix(_ data: TrainerWeekLoadData) -> String {
        data.plannedKilometers.map { String(format: C.plannedVolumeFormat, $0) } ?? C.kilometerSuffix
    }

    static func planned(_ score: Int) -> String {
        String(format: C.plannedFormat, score)
    }

    static func average(_ score: Int) -> String {
        String(format: C.averageFormat, score)
    }

    static func markerCenter(average: Int, width: CGFloat) -> CGFloat {
        let step = (width + C.barSpacing) / CGFloat(C.segments)
        let center = CGFloat(average) * step - C.barSpacing / 2
        return min(max(center, C.markerWidth / 2), width - C.markerWidth / 2)
    }

    private static func kilometers(_ value: Double) -> String {
        WorkoutFormat.kilometers(value * TrainerConstants.metersPerKilometer)
    }
}
