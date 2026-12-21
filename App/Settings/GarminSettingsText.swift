import Foundation

enum GarminSettingsText {
    static let syncTitle = "Sincronização"
    static let syncNow = "Sincronizar agora"
    static let cancel = "Cancelar"
    static let lastSync = "Último sync"
    static let never = "nunca"
    static let keyPlaceholder = "Cole a chave aqui"
    static let saveKey = "Salvar chave"
    static let keySaved = "Chave salva."
    static let testConnection = "Testar conexão"
    static let testing = "Testando…"
    static let connectionTitle = "Conexão"
    static let stateRow = "Estado"
    static let keyGroup = "Chave"
    static let keyStoredShort = "fica no Keychain deste aparelho"
    static let syncingDetail = "Sincronizando atividades e saúde"
    static let percentSize: CGFloat = 30

    static func connectedAt(_ date: Date) -> String { "conectado às \(date.formatted(date: .omitted, time: .shortened))" }
    static func percent(_ progress: Double) -> String { "\(Int((progress * 100).rounded(.down)))%" }
    static func keyNotSaved(_ error: Error) -> String { "Não salvou no Keychain: \(error)" }
}
