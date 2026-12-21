import Foundation

enum GarminZonesConstants {
    static let enabledDefaultsKey = "garminZonesSync"
    static let updatedAtDefaultsKey = "garminZonesUpdatedAt"
    static let sectionTitle = "Zonas de FC de corrida"
    static let toggle = "Manter iguais às do app"
    static let updatedShort = "Atualizadas"
    static let garminGroup = "No Garmin"
    static let failedBadge = "não atualizou"
    static let firstZone = 2
    static let swatchSize: CGFloat = 14
    static let swatchCorner: CGFloat = 3
    static let never = "ainda não"
    static let retry = "Tentar de novo"
    static let note = "Só mexe nas zonas de corrida. As zonas gerais e de outros esportes ficam como estão."
    static let noThreshold = "O app ainda não tem o seu limiar de corrida."
    static let zoneNames = ["Z2", "Z3", "Z4", "Z5"]
    static let rangeFormat = "%d–%d"
    static let lastFormat = "%d ou mais"

    static func groupTitle(_ threshold: Int) -> String { "Zonas · limiar \(threshold) bpm" }
}
