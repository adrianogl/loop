import Foundation

enum MFITAccountConstants {
    static let disconnectConfirmation = DSConfirmContent(title: disconnectTitle, subtitle: disconnectMessage, confirmTitle: disconnect, style: .neutral)

    static let sectionTitle = "Conta MFIT"
    static let footer = "A senha vai direto para o MFIT e não fica salva. O app guarda só o acesso, no Keychain deste aparelho, e lê os treinos que o professor monta."
    static let emailPlaceholder = "E-mail do MFIT"
    static let passwordPlaceholder = "Senha"
    static let signIn = "Entrar"
    static let signingIn = "Entrando…"
    static let disconnect = "Desconectar"
    static let disconnectTitle = "Desconectar o MFIT?"
    static let disconnectMessage = "Os treinos que já estão no app ficam. Os treinos novos do professor param de chegar até você conectar de novo."
    static let stateRow = "Estado"
    static let invalidCredentials = "E-mail ou senha incorretos."
    static let failed = "Não conectou ao MFIT. Tente de novo mais tarde."
    static let statusConnected = "Conectado"
    static let statusDisconnected = "Desconectado"
    static let teacherCheckedKey = "mfitTeacherChecked"
    static let useWorkouts = "Usar os treinos do MFIT"
    static let useWorkoutsOn = "Aparecem no Hoje, no Plano e no relógio"
    static let useWorkoutsOff = "A conta continua conectada"
    static let returnRow = "Volta em"
    static let returnManual = "quando eu ligar"
    static let returnManualNote = "Os treinos do professor voltam quando você ligar de novo."
    static let returnDateNote = "Os treinos do professor voltam sozinhos nessa data."
    static let minimumReturnDays = 7
    static let daysTitle = "Dias dos treinos"
    static let daysFooter = "O MFIT não diz o dia de cada treino. Por padrão o 1º fica na segunda, o 2º na quarta e o 3º na sexta."
    static let noDay = "sem dia"
    static let weekdayNames = ["segunda", "terça", "quarta", "quinta", "sexta", "sábado", "domingo"]
}
