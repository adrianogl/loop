import Insights

enum TrainerHillsText {
    static let section = "Subidas"
    static let toggle = "Treinos em subida"
    static let runName = "Rodagem com subidas"
    static let easyStep = "Rodagem leve"
    static let place = "Precisa de uma subida de uns 200 m, de 4% a 6%, ou esteira."
    static let hardEffort = "esforço forte, sem pace"
    static let looseEffort = "solto e rápido, sem pace"
    static let walkTitle = "Volta caminhando"
    static let note = "Suba solto e rápido, sem forçar, e volte caminhando até recuperar."
    static let sprintsTitleFormat = "%d × %@ em subida"

    static func caption(focus: TrainerFocus?, isOn: Bool) -> String {
        guard isOn else { return offCaption(focus) }
        return "\(onCaption(focus)) \(place)"
    }

    private static func onCaption(_ focus: TrainerFocus?) -> String {
        switch focus {
        case .performance: "Na base, em semanas alternadas: 8 × 200 m no lugar dos tiros curtos."
        case .volume: "Na base, em semanas alternadas: 6 × 100 m no fim de uma rodagem."
        case .endurance: "Na base, em semanas alternadas: 6 × 100 m no fim de uma rodagem."
        case .speed: "Na base, na primeira semana de cada bloco: 8 × 200 m no lugar dos tiros curtos."
        case .maintenance: "Um VO2 sim, um não: 8 × 200 m no lugar dos tiros no plano."
        case .comeback: "Só na segunda metade, junto com o limiar: 6 × 100 m no fim de uma rodagem, em semanas alternadas."
        case nil: "Na base, em semanas alternadas: 8 × 200 m no lugar do VO2 no plano."
        }
    }

    private static func offCaption(_ focus: TrainerFocus?) -> String {
        switch focus {
        case .performance: "Na base, os tiros curtos ficam todos no plano."
        case .volume: "As rodagens da base ficam sem subida."
        case .endurance: "As rodagens da base ficam sem subida."
        case .speed: "Os tiros curtos ficam todos no plano."
        case .maintenance: "O VO2 fica todo no plano."
        case .comeback: "As rodagens ficam sem subida."
        case nil: "Na base, o VO2 fica todo no plano."
        }
    }

    static func isHillRun(_ title: String?) -> Bool {
        title?.localizedCaseInsensitiveContains(runName) ?? false
    }
}
