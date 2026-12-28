import Foundation

public enum WatchRunConstants {
    public static let version = 2
    public static let maximumSteps = 80
    public static let maximumBlocks = 20
    public static let blockNameMaxLength = 12
    public static let maximumStepMeters = 50_000
    public static let maximumStepSeconds = 7_200
    public static let paceRange = 120...900
    public static let zoneRange = 0...5
    public static let labelMaxLength = 14
    static let longLabel = "LONGÃO"
    static let easyLabel = "RODAGEM"
    static let recoveryLabel = "REGENERATIVO"
    static let thresholdLabel = "LIMIAR"
    static let paceLabel = "RITMO"
    static let vo2Label = "VO2"
    static let progressiveLabel = "PROGRESSIVO"
    static let hillsLabel = "SUBIDAS"
    static let shortRepsLabel = "TIROS CURTOS"
    static let tempoLabel = "TEMPO"
    static let fartlekLabel = "FARTLEK"
    static let defaultLabel = "TREINO"
    static let titleLabels: [(keys: [String], label: String)] = [
        (["progressiv"], progressiveLabel),
        (["longao"], longLabel),
        (["fartlek"], fartlekLabel),
        (["regenerativ", "opcional"], recoveryLabel),
        (["rodagem com subidas"], easyLabel),
        (["subidas"], hillsLabel),
        (["tiros curtos"], shortRepsLabel),
        (["rodagem", "media-longa"], easyLabel),
        (["ritmo", "pace-alvo"], paceLabel),
        (["limiar"], thresholdLabel),
        (["vo2"], vo2Label),
        (["tempo"], tempoLabel),
    ]
    static let blockLabels: [String: String] = [
        longLabel: "Longão", easyLabel: "Rodagem", recoveryLabel: "Regenerativo", thresholdLabel: "Limiar",
        paceLabel: "Ritmo", vo2Label: "VO2", progressiveLabel: "Progressivo", defaultLabel: "Treino",
        hillsLabel: "Subidas", shortRepsLabel: "Tiros", tempoLabel: "Tempo", fartlekLabel: "Fartlek",
    ]
    static let warmupName = "Aquec."
    static let cooldownName = "Desaq."
    static let jogName = "Trote"
    static let pauseName = "Pausa"
    static let seriesSymbol = "×"
    static let zoneNamePrefix = "Z"
    static let namedZones = 1...2
    static let metersUnit = "m"
    static let kilometersUnit = "km"
    static let minutesUnit = "min"
    static let secondsUnit = "s"
    static let secondsPerMinute = 60
    static let kilometerFractionDigits = 2
    static let decimalLocale = Locale(identifier: "pt_BR")
    static let metersPerKilometer = 1_000.0
    static let courseToleranceMeters = 1.0
    static let sameBandSeconds = 1.0
    static let defaultPaces: [WatchRunStepKind: Double] = [
        .warmup: 360, .steady: 330, .interval: 270, .recovery: 390, .cooldown: 375, .stride: 240,
    ]
}
