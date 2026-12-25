import Foundation

enum InstallExpiryText {
    static let pageTitle = "Validade da instalação"
    static let locale = Locale(identifier: "pt_BR")

    static func notice(expiry: Date, daysLeft: Int, source: InstallSource, calendar: Calendar) -> InstallExpiryNotice {
        let isLastDay = daysLeft <= 0
        return InstallExpiryNotice(
            title: "O app vence \(relativeDay(daysLeft)) às \(time(expiry, calendar: calendar))",
            detail: isLastDay ? "Depois disso ele não abre até renovar" : renewLine(source), isLastDay: isLastDay
        )
    }

    static func notificationTitle(expiry: Date, daysLeft: Int, calendar: Calendar) -> String {
        "O loop vence \(relativeDay(daysLeft)) às \(time(expiry, calendar: calendar))"
    }

    static func notification(daysLeft: Int, source: InstallSource, device: String) -> String {
        if daysLeft <= 0 { return "Depois disso ele não abre até renovar. Seus dados ficam." }
        return switch source {
        case .mac: "Deixe o \(device) desbloqueado em um Wi-Fi para renovar. Longe do Mac, ligue também o Tailscale."
        case .invite: "Conecte o \(device) ao computador e renove pelo Sideloadly."
        }
    }

    static func headline(daysLeft: Int) -> String { "Vence \(relativeDay(daysLeft))," }

    static func headlineDate(expiry: Date, calendar: Calendar) -> String {
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        style = style.weekday(.abbreviated)
        return "\(expiry.formatted(style)), \(day(expiry, calendar: calendar)), às \(time(expiry, calendar: calendar))."
    }

    static func steps(source: InstallSource, connection: InstallConnection?, device: String) -> [InstallExpiryStep] {
        let kept = InstallExpiryStep(mark: .done, title: "Seus dados ficam", detail: "Treinos, plano e ajustes continuam depois de renovar.")
        switch source {
        case .mac:
            return [
                InstallExpiryStep(mark: connectionMark(connection), title: "Wi-Fi", detail: connectionLine(connection)),
                InstallExpiryStep(mark: .number(1), title: "Deixe o \(device) desbloqueado", detail: "O Mac tenta a cada 30 min, das 7h às 22h, com a tela acesa."),
                InstallExpiryStep(mark: .number(2), title: "Ou ligue no Mac por cabo", detail: "Funciona sem Wi-Fi."),
                kept,
            ]
        case .invite:
            return [
                InstallExpiryStep(mark: .number(1), title: "Conecte o \(device) ao computador", detail: "Use o cabo e o computador da primeira instalação."),
                InstallExpiryStep(mark: .number(2), title: "Instale de novo pelo Sideloadly", detail: "Arraste o loop.ipa e clique em Start, com a mesma Apple ID."),
                kept,
            ]
        }
    }

    static func day(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.day, .month], from: date)
        return String(format: "%02d/%02d", parts.day ?? 0, parts.month ?? 0)
    }

    static func time(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    private static func relativeDay(_ daysLeft: Int) -> String { daysLeft <= 0 ? "hoje" : "amanhã" }

    private static func renewLine(_ source: InstallSource) -> String {
        switch source {
        case .mac: "Conecte a um Wi-Fi para renovar"
        case .invite: "Conecte ao computador para renovar"
        }
    }

    private static func connectionMark(_ connection: InstallConnection?) -> InstallExpiryStepMark {
        switch connection {
        case .cellular, .offline: .attention
        case .wifi, nil: .neutral
        }
    }

    private static func connectionLine(_ connection: InstallConnection?) -> String {
        switch connection {
        case .wifi: "Conectado. Longe do Mac, ligue também o Tailscale."
        case .cellular: "Você está na rede móvel. Entre em um Wi-Fi. Longe do Mac, ligue também o Tailscale."
        case .offline: "Você está sem Wi-Fi. Entre em uma rede. Longe do Mac, ligue também o Tailscale."
        case nil: "Entre em um Wi-Fi. Longe do Mac, ligue também o Tailscale."
        }
    }
}
