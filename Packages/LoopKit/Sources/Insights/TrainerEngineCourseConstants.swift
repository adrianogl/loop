import Metrics

enum TrainerEngineCourseConstants {
    static let maximumGarminSteps = 50
    static let uncutStepMeters = 400.0
    static let minimumPieceMeters = CourseSegmentsConstants.minimumSegmentMeters
    static let minimumSegmentGrowthFactor = 1.5
    static let positionToleranceMeters = 0.001
    static let hillToleranceMeters = 1.0
}
