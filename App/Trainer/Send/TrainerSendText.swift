import Foundation
import GarminAPI
import LoopCore

enum TrainerSendText {
    static let title = "Enviar ao Garmin"
    static let empty = "Nada para enviar nesses dias."
    static let runFromAdvisory = "A corrida vem da assessoria. Ligue \"Corrida do treinador\" quando passar a seguir o treinador."
    static let runIgnoresAdvisory = "Ligado, as corridas da assessoria (Treinus) saem do Hoje, de Treinos e do mostrador. No Garmin elas continuam até você desconectar a Treinus."
    static let autoLabel = "Envio automático"
    static let autoHint = "Ligado, o app manda sozinho quando o plano mudar. Só a semana publicada fica no relógio: a próxima entra depois do último treino da semana ou no horário de publicação, no menu ⋯ do Plano."
    static let onlyApp = "Só treinos criados pelo app são trocados ou apagados no Garmin."
    static let needsLogin = "Entre na conta Garmin em Mais › Garmin para enviar."
    static let phoneOnly = "Sem a conta do loop conectada, o envio ao Garmin sai só do iPhone."
    static let busy = "O outro aparelho está enviando agora. Tente de novo em instantes."
    static let unavailable = "Não deu para falar com o servidor do loop, e nada foi enviado. Tente de novo quando tiver conexão."
    static let syncFailed = "sem conexão com o servidor do loop"
    static let statusNew = "novo"
    static let statusChanged = "mudou"
    static let statusCurrent = "no Garmin"
    static let removedOne = "1 treino que saiu do plano será apagado do Garmin."
    static let removedFormat = "%d treinos que saíram do plano serão apagados do Garmin."
    static let sendOne = "Enviar 1 treino"
    static let sendFormat = "Enviar %d treinos"
    static let upToDate = "Tudo já está no Garmin"
    static let sending = "Enviando…"
    static let resultFormat = "%d enviado(s), %d apagado(s)"
    static let failedFormat = ", %d com erro"
    static let failedReasonFormat = ", %d com erro: %@"

    static func blocked<Value>(_ outcome: GarminSendOutcome<Value>) -> String? {
        switch outcome {
        case .done: nil
        case .busy: busy
        case .unavailable: unavailable
        case .phoneOnly: phoneOnly
        }
    }

    static func errorReason(_ error: Error) -> String {
        switch error {
        case GarminAccountError.sessionExpired, GarminAccountError.invalidCredentials, GarminAccountError.exchangeFailed:
            "a sessão do Garmin venceu, conecte de novo em Mais › Garmin"
        case GarminAccountError.rateLimited:
            "o Garmin limitou os envios, tente de novo em alguns minutos"
        case GarminAccountError.unexpectedResponse(let status):
            "o Garmin recusou (código \(status))"
        case let error as URLError where error.code == .notConnectedToInternet:
            "sem internet"
        default:
            "erro no envio (\(String(describing: error)))"
        }
    }
    static let close = "Fechar"
    static let settingsSection = "O que vai para o relógio"
    static let runLane = "Corridas do plano"
    static let mfitLane = "Treinos do MFIT"
    static let excludedStatus = "fica de fora"
    static let currentMark = "✓ "
    static let warningMark = "! "

    static func countCaption(_ count: Int) -> String {
        count == 1 ? "treino para enviar" : "treinos para enviar"
    }

    static func headline(new: Int, changed: Int, removed: Int, apple: Bool) -> String {
        var parts: [String] = []
        if new > 0 { parts.append(new == 1 ? "1 novo" : "\(new) novos") }
        if changed > 0 { parts.append(changed == 1 ? "1 que mudou" : "\(changed) que mudaram") }
        guard !parts.isEmpty || removed > 0 else { return apple ? appleUpToDate + "." : upToDate + "." }
        var text = parts.joined(separator: " e ")
        if removed > 0 {
            let removedText = removed == 1 ? "1 sai do Garmin" : "\(removed) saem do Garmin"
            text = text.isEmpty ? removedText : text + ". " + removedText
        }
        return text.prefix(1).uppercased() + text.dropFirst() + "."
    }
    static let mfitHint = "Exercício do professor sem par no catálogo da Garmin vai com o nome dele, como exercício livre. Se o professor mudar o programa, os treinos já enviados são trocados."
    static let mfitChip = "MFIT"

    static func mfitCaption(count: Int) -> String {
        "Na semana publicada: \(count == 1 ? "1 treino" : "\(count) treinos")"
    }

    static func windowLabel(first: Day, last: Day) -> String {
        "Semana no relógio: \(WeeklyPublishText.cardRange(first, last))"
    }
    static let appleTitle = "Enviar ao Apple Watch"
    static let appleOnlyApp = "Os treinos aparecem no app Exercício, em Treinos personalizados, no dia certo. A força vai com a duração; os exercícios ficam no iPhone."
    static let appleStatusCurrent = "no relógio"
    static let appleUpToDate = "Tudo já está no relógio"

    static func filterName(_ filter: TrainerSendFilter) -> String {
        switch filter {
        case .run: "Corrida"
        case .strength: "Força"
        case .both: "Os dois"
        }
    }

    static func autoName(_ filter: TrainerSendFilter?) -> String {
        switch filter {
        case nil: "Desligado"
        case .run: "Só corrida"
        case .strength: "Só força"
        case .both: "Os dois"
        }
    }

    static func status(_ status: TrainerSendStatus) -> String {
        switch status {
        case .new: statusNew
        case .changed: statusChanged
        case .current: statusCurrent
        }
    }

    static func sendTitle(_ count: Int) -> String {
        count == 1 ? sendOne : String(format: sendFormat, count)
    }

    static func removed(_ count: Int) -> String {
        count == 1 ? removedOne : String(format: removedFormat, count)
    }
}
