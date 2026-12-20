import CoreGraphics

enum SyncStatusPillConstants {
    static let syncingTitle = "Sincronizando"
    static let updatedTitle = "Atualizado agora"
    static let failedTitle = "Não sincronizou"
    static let failedDetail = "tocar para tentar de novo"
    static let separator = " · "
    static let finishedSeconds = 3.0
    static let fadeSeconds = 0.2
    static let horizontalPadding: CGFloat = 12
    static let verticalPadding = DSSpacing.tight
    static let spacing = DSSpacing.tight
    static let bottomPadding = DSSpacing.tight
}
