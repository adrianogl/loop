enum SameEffortConstants {
    static let groupSizes: [SameEffortKind: Int] = [.easy: 8, .threshold: 6]
    static let minimumBlockMeters = 800.0
    static let smallestChange = 0.01
    static let requiredChance = 0.9
    static let blockWarmupSeconds = 60.0
    static let minimumHeartRateSamples = 6
    static let maximumSlopeError = 0.25
    static let metersPerKilometer = 1_000.0
    static let integrationSteps = 2_000

    static let longRunGroup = 4
    static let longRunMinimumMeters = 14_900.0
    static let longRunStart = 3_000.0..<8_000.0
    static let longRunEnd = 10_000.0..<15_000.0
    static let longRunMinimumSamples = 100
    static let longRunMinimumSpeed = 2.0
    static let enduranceLimit = 5.0
}
