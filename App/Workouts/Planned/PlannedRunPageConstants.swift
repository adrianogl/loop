import Insights

enum PlannedRunPageConstants {
    static let period = "."
    static let coachOrigin = "Do seu treinador, pela Garmin"
    static let trainerOrigin = "Do treinador do loop, pela Garmin"
    static let distance = "distância"
    static let time = "tempo previsto"
    static let pace = "pace"
    static let blocksPace = "pace dos blocos"
    static let blocks = "nos blocos"
    static let blockSeparator = " + "
    static let seriesFormat = "%d × %@"
    static let partsFormat = "%d trechos"
    static let continuousTargetFormat = "A %@"
    static let maximumListedBlocks = 3
    static let zoneCaptions: [TrainerDayKind: String] = [.threshold: "no limiar", .vo2max: "em VO2"]
    static let workNames: [TrainerDayKind: String] = [.threshold: "Limiar", .vo2max: "VO2 máx"]

    static let blockName = "Bloco"
    static let steadyName = "Ritmo constante"
    static let partName = "Trecho"
    static let warmupName = "Aquecimento"
    static let cooldownName = "Desaquecimento"
    static let recoveryName = "Recuperação"
    static let detailSeparator = " · "
    static let heartRateFormat = "FC %d–%d"
    static let secondsFormat = "%d s"
    static let minutesFormat = "%d min"
    static let minutesAndSecondsFormat = "%d min %d s"
    static let secondsPerMinute = 60
    static let openStepSeconds = 60.0
}
