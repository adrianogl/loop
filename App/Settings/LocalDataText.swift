enum LocalDataText {
    static let keep = "Manter os dados"
    static let confirmation = DSConfirmContent(title: confirmTitle, subtitle: confirmMessage, confirmTitle: delete, keepTitle: keep, style: .destructive)

    static let sectionTitle = "Neste aparelho"
    static let delete = "Apagar dados locais"
    static let dataRow = "Dados locais"
    static let confirmTitle = "Apagar todos os dados locais?"
    static let confirmMessage = "Treinos, dados diários e provas saem deste aparelho. A chave continua no Keychain e o próximo sync baixa o histórico de novo."
    static let deleted = "Dados locais apagados."

    static func failed(_ error: Error) -> String { "Não apagou: \(error)" }
}
