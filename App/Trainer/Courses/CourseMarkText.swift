import Foundation

enum CourseMarkText {
    static let water = "Água"
    static let crossing = "Cruzamento"
    static let crossings = "Cruzamentos"
    static let credit = "© OpenStreetMap"
    static let hint = "Escolha Água ou Cruzamento e toque no traçado para marcar. Toque de novo no ponto para tirar."
    static let mapLabel = "Mapa para marcar água e cruzamentos no percurso"
    static let save = "Salvar percurso"
    static let searching = "procurando…"
    static let searchFailed = "Não deu para buscar os cruzamentos."
    static let savesWithoutCrossings = "Dá para salvar agora, mas o percurso fica sem os cruzamentos, que ainda estão carregando."
    static let savesWithSomeCrossings = "Dá para salvar agora, mas podem faltar cruzamentos: a busca ainda não terminou."
    static let tooLong = "O percurso é longo: faltam os cruzamentos de uma parte."
    static let noWater = "nenhuma"
    static let noCrossing = "nenhum"

    static func rowTitle(_ kind: CourseMarkKind) -> String {
        kind == .water ? water : crossings
    }

    static func water(_ positions: CourseMarkPositions) -> String {
        places(positions.water) ?? noWater
    }

    static func crossings(_ marks: [CourseMark]) -> String {
        let count = count(marks)
        return count == 0 ? noCrossing : "\(count)"
    }

    static func crossings(_ marks: [CourseMark], state: CourseCrossingState, hasChanged: Bool) -> String {
        let count = count(marks)
        if state == .loading, count == 0 { return searching }
        if state == .done(.failed), count == 0 { return "" }
        guard count > 0, !hasChanged else { return crossings(marks) }
        return count == 1 ? "1 sugerido pelo mapa" : "\(count) sugeridos pelo mapa"
    }

    static func notice(_ state: CourseCrossingState) -> String? {
        switch state {
        case .done(.failed): searchFailed
        case .done(.tooLong): tooLong
        case .idle, .loading, .done(.none): nil
        }
    }

    static func saveNotice(_ marks: [CourseMark], state: CourseCrossingState) -> String? {
        guard state == .loading else { return nil }
        return count(marks) == 0 ? savesWithoutCrossings : savesWithSomeCrossings
    }

    static func onTheWay(_ kind: CourseMarkKind, _ positions: CourseMarkPositions, leg: CourseMapLeg = .whole) -> String {
        switch kind {
        case .water: places(positions.water) ?? "\(noWater) \(stretch(leg, whole: "no trecho"))"
        case .crossing: "\(positions.crossings.isEmpty ? noCrossing : "\(positions.crossings.count)") \(stretch(leg, whole: "no caminho"))"
        }
    }

    private static func stretch(_ leg: CourseMapLeg, whole: String) -> String {
        switch leg {
        case .whole: whole
        case .out: "na ida"
        case .back: "no retorno"
        }
    }

    private static func count(_ marks: [CourseMark]) -> Int {
        marks.filter { $0.kind == .crossing }.count
    }

    private static func places(_ meters: [Double]) -> String? {
        guard !meters.isEmpty else { return nil }
        guard meters.count <= CourseMarksConstants.maximumListed else { return "\(meters.count) vezes" }
        return meters.map { "km\u{00A0}" + CourseText.shortKilometers($0) }.joined(separator: CourseText.separator)
    }
}
