import Foundation
import Metrics

enum CourseEditorText {
    static let create = "Criar percurso"
    static let createShort = "Criar"
    static let title = "Novo percurso"
    static let marksTitle = "Pontos do percurso"
    static let undo = "Desfazer"
    static let freehand = "À mão"
    static let freehandHint = "Liga cada toque em linha reta, sem seguir as ruas"
    static let continueButton = "Continuar"
    static let back = "Voltar"
    static let kilometers = "km"
    static let climbLabel = "subida total"
    static let climbLoading = "Calculando a subida…"
    static let climbUnavailable = "Sem altitude ainda"
    static let routeFailed = "Sem rota neste trecho. Ficou uma linha reta."
    static let startHint = "Toque para marcar a largada"
    static let streetsHint = "Toque para seguir pelas ruas até o ponto"
    static let straightHint = "Toque para ligar em linha reta até o ponto"
    static let editHint = "Toque para continuar. Segure para corrigir."
    static let streets = "Pelas ruas"
    static let straight = "Linha reta"
    static let legOptions = [DSSegmentOption(value: false, title: streets), DSSegmentOption(value: true, title: straight)]
    static let streetsNote = "Segue o caminho a pé do mapa."
    static let straightNote = "Liga os dois pontos direto, sem seguir as ruas."
    static let addPoint = "Incluir ponto aqui"
    static let removePoint = "Apagar ponto"
    static let moveNote = "Segure o ponto e arraste para mudar de lugar."
    static let startTitle = "Largada"
    static let closingTitle = "Volta até a largada"
    static let done = "Pronto"
    static let routingHint = "Procurando o caminho…"
    static let mapLabel = "Mapa para desenhar o percurso"
    static let kindOptions = [
        DSSegmentOption(value: CourseKind.loop, title: "Volta fechada"),
        DSSegmentOption(value: CourseKind.outAndBack, title: "Ida e volta"),
        DSSegmentOption(value: CourseKind.pointToPoint, title: "Ponto a ponto"),
    ]

    static func kindNote(_ kind: CourseKind) -> String {
        switch kind {
        case .loop: "O último trecho volta sozinho até a largada."
        case .outAndBack: "Desenhe só a ida. O app calcula a volta pelo mesmo caminho."
        case .pointToPoint: "Largada e chegada em lugares diferentes. Treino de outro tamanho vira na metade e volta à largada."
        }
    }

    static func hint(hasStart: Bool, isFreehand: Bool, isRouting: Bool, hasPath: Bool = false) -> String {
        if isRouting { return routingHint }
        guard hasStart else { return startHint }
        if isFreehand { return straightHint }
        return hasPath ? editHint : streetsHint
    }

    static func pointTitle(meters: Double, isStart: Bool) -> String {
        isStart ? startTitle : "Ponto no km \(CourseText.shortKilometers(meters))"
    }

    static func legTitle(meters: Double, isClosing: Bool) -> String {
        isClosing ? closingTitle : "Trecho no km \(CourseText.shortKilometers(meters))"
    }

    static func legLength(_ meters: Double) -> String {
        let length = meters < 1_000 ? "\(Int(meters.rounded())) m" : "\(CourseText.shortKilometers(meters)) km"
        return "\(length) entre os dois pontos"
    }

    static func distance(_ nominalMeters: Double) -> String {
        CourseText.shortKilometers(nominalMeters)
    }

    static func detail(kind: CourseKind, measured: Double, nominal: Double) -> String? {
        guard measured > 0 else { return nil }
        switch kind {
        case .loop, .pointToPoint:
            return measuredNote(measured, nominal: nominal)
        case .outAndBack:
            let outbound = CourseText.shortKilometers(measured / 2)
            let turn = turn(nominal / 2)
            guard outbound != turn else { return "\(outbound) km de ida · vira no km \(turn)" }
            return ["vira no km \(turn)", measuredNote(measured, nominal: nominal)].compactMap { $0 }.joined(separator: CourseText.separator)
        }
    }

    static func climb(_ meters: Double) -> String {
        "↑ \(Int(meters.rounded())) m"
    }

    static func climbNote(_ elevation: CourseEditorElevation) -> String? {
        switch elevation {
        case .none: nil
        case .loading: climbLoading
        case .unavailable: climbUnavailable
        case .ready: climbLabel
        }
    }

    static func straightNotice(count: Int, isLast: Bool) -> String? {
        guard count > 0 else { return nil }
        if isLast { return routeFailed }
        return count == 1 ? "1 trecho ficou em linha reta, sem rota." : "\(count) trechos ficaram em linha reta, sem rota."
    }

    static func spoken(kind: CourseKind, measured: Double, nominal: Double, elevation: CourseEditorElevation, gain: Double?) -> String {
        let climb = gain.map { "\(Int($0.rounded())) metros de \(climbLabel)" } ?? climbNote(elevation)
        return ["\(distance(nominal)) quilômetros", detail(kind: kind, measured: measured, nominal: nominal), climb].compactMap { $0 }.joined(separator: ", ")
    }

    private static func measuredNote(_ measured: Double, nominal: Double) -> String? {
        let text = CourseText.shortKilometers(measured)
        return text == distance(nominal) ? nil : "medido: \(text) km"
    }

    private static func turn(_ meters: Double) -> String {
        let hundredths = (meters / 10).rounded()
        guard hundredths.truncatingRemainder(dividingBy: 10) != 0 else { return CourseText.shortKilometers(meters) }
        return String(format: "%.2f", hundredths / 100).replacingOccurrences(of: ".", with: ",")
    }
}
