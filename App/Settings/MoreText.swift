import Foundation

enum MoreText {
    static let trainingSection = "Plano"
    static let watchSection = "Relógio"
    static let connectionsSection = "Conexões"
    static let appSection = "App"
    static let run = "Corrida"
    static let strength = "Força"
    static let history = "Histórico do plano"
    static let garmin = "Garmin"
    static let strava = "Strava"
    static let mfit = "MFIT"
    static let claude = "Claude"
    static let account = "Conta"
    static let notice = "Avisos"
    static let appearance = "Aparência"
    static let week = WeekStartText.title
    static let about = "Sobre"
    static let separator = " · "
    static let synced = "sincronizado"
    static let admin = "admin"
    static let stravaSummaryOn = "resumo nas corridas ligado"
    static let badgeConnected = "conectado"
    static let badgeReconnect = "entrar de novo"
    static let badgeDisconnected = "desconectado"
    static let badgeTokenActive = "token ativo"
    static let badgeTokenMissing = "sem token"
    static let attention = "Conexão precisa de atenção"
    static let tokenActive = "Token ativo"
    static let tokenMissing = "Sem token"
    static let morningNoticeFormat = "Manhã a partir das %@"
    static let morningNoticeOff = "Manhã desligado"
    static let workoutNoticeOn = "treino ligado"
    static let workoutNoticeOff = "treino desligado"
    static let dataStored = "Guardados neste aparelho"
    static let dataInMemory = "Usando memória"
    static let storeErrorTitle = "Não abriu o banco local"
    static let storeErrorFormat = "O app está usando memória: %@"
    static let storeSectionTitle = "Banco local"
    static let sentenceEnd = ". "
    static let noRunPlan = "Sem plano de corrida"
    static let cycleEnded = "ciclo encerrado"
    static let noStrengthPlan = "Sem plano de força"
    static let noCourses = "Nenhum percurso"
    static let noHistory = "Sem mudanças"
    static let licenses = "licenças"
    static let garminOnWatch = "No Garmin"
    static let garminZonesRow = "Zonas de FC de corrida"
    static let garminZonesOn = "iguais às do app"
    static let garminZonesOff = "desligado"
    static let garminKeyRow = "Chave da Personal API"
    static let garminKeySaved = "guardada"
    static let garminKeyMissing = "nenhuma"
    static let watchTokenRow = "Token do mostrador"
    static let invitesRow = "Convites"
    static let emailsSection = "E-mails"
    static let historyEmpty = "Ainda não há mudanças nem ciclos anteriores. O histórico aparece quando o plano muda."

    static func devices(_ count: Int) -> String { count == 1 ? "1 aparelho" : "\(count) aparelhos" }
    static func strengthPerWeek(_ count: Int) -> String { "\(count)×/sem" }
    static func courses(_ count: Int) -> String { count == 1 ? "1 percurso" : "\(count) percursos" }
    static func bindings(_ count: Int) -> String { count == 1 ? "1 vínculo" : "\(count) vínculos" }
    static func changes(_ count: Int) -> String { count == 1 ? "1 mudança nesta semana" : "\(count) mudanças nesta semana" }
    static func cycles(_ count: Int) -> String { count == 1 ? "1 ciclo" : "\(count) ciclos" }
    static func version(_ installed: String) -> String { "Versão \(installed)" }
}
