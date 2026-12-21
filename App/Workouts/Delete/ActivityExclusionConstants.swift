import Foundation

enum ActivityExclusionConstants {
    static let fileName = "activity-exclusions.json"
    static let blobId = "activityExclusions"
    static let syncedStampKey = "activityExclusionsSynced"
    static let activityPathFormat = "/activity-service/activity/%lld"
    static let deleteTitle = "Excluir treino"
    static let deleteSymbol = "trash"
    static let confirmTitle = "Excluir este treino?"
    static let keep = "Manter o treino"
    static let ownLoopLabel = "loop, nos seus aparelhos"
    static let ownLoopValue = "sai"
    static let ownGarminLabel = "Garmin Connect"
    static let ownGarminValue = "apagado lá também"
    static let ownTotalsLabel = "Carga, semana e evolução"
    static let ownTotalsValue = "recalculadas"
    static let undoText = "Treino excluído. No Garmin Connect, ele continua."
    static let pendingOpacity = 0.45
    static let failureSeconds = 8.0
    static let labelSeparator = " · "

    static func ownConfirmation(subtitle: String?) -> DSConfirmContent {
        DSConfirmContent(
            title: confirmTitle,
            subtitle: subtitle,
            irreversible: true,
            groups: [DSConfirmGroup(rows: [
                DSConfirmRow(label: ownLoopLabel, value: ownLoopValue),
                DSConfirmRow(label: ownGarminLabel, value: ownGarminValue),
                DSConfirmRow(label: ownTotalsLabel, value: ownTotalsValue),
            ])],
            confirmTitle: deleteTitle,
            keepTitle: keep,
            style: .destructive
        )
    }
    static let garminFailed = "Não consegui apagar no Garmin Connect. Nada foi excluído; tente de novo."
    static let noGarmin = "Entre na conta Garmin em Mais › Garmin para apagar este treino no Garmin Connect."
}
