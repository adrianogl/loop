import Foundation

public enum WatchRunConstants {
    public static let version = 1
    public static let maximumSteps = 80
    public static let maximumRing = 40
    public static let maximumHeatHours = 12
    public static let maximumStepMeters = 50_000
    public static let maximumStepSeconds = 7_200
    public static let paceRange = 120...900
    public static let deltaLimit = 60
    public static let zoneRange = 0...5
    public static let labelMaxLength = 14
    static let longLabel = "LONGÃO"
    static let easyLabel = "RODAGEM"
    static let recoveryLabel = "REGENERATIVO"
    static let thresholdLabel = "LIMIAR"
    static let paceLabel = "RITMO"
    static let vo2Label = "VO2"
    static let progressiveLabel = "PROGRESSIVO"
    static let defaultLabel = "TREINO"
    static let titleLabels: [(keys: [String], label: String)] = [
        (["progressiv"], progressiveLabel),
        (["longao"], longLabel),
        (["regenerativ", "opcional"], recoveryLabel),
        (["rodagem", "media-longa"], easyLabel),
        (["ritmo", "pace-alvo"], paceLabel),
        (["limiar"], thresholdLabel),
        (["vo2", "subidas"], vo2Label),
    ]
    static let metersPerKilometer = 1_000.0
    static let courseToleranceMeters = 1.0
    static let sameBandSeconds = 1.0
    static let defaultPaces: [WatchRunStepKind: Double] = [
        .warmup: 360, .steady: 330, .interval: 270, .recovery: 390, .cooldown: 375, .stride: 240,
    ]
}
