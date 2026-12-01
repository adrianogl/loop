import Foundation

enum GarminSettingsText {
    static let syncTitle = "Sincronização"
    static let syncNow = "Sincronizar agora"
    static let cancel = "Cancelar"
    static let lastSync = "Último sync"
    static let never = "nunca"
    static let keyPlaceholder = "Cole a chave aqui"
    static let saveKey = "Salvar chave"
    static let keyStored = "Há uma chave guardada no Keychain deste aparelho."
    static let keyMissing = "Nenhuma chave guardada neste aparelho."
    static let keySaved = "Chave salva."
    static let testConnection = "Testar conexão"
    static let testing = "Testando…"
    static let connectionTitle = "Conexão"

    static func syncing(_ progress: Double) -> String { "Sincronizando \(Int((progress * 100).rounded(.down)))%" }
    static func connectedAt(_ date: Date) -> String { "Conectado em \(date.formatted(date: .omitted, time: .shortened))" }
    static func keyNotSaved(_ error: Error) -> String { "Não salvou no Keychain: \(error)" }
}
