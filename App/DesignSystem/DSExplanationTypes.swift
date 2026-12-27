struct DSExplanationItem: Equatable, Identifiable {
    let title: String
    let text: String

    var id: String { title }
}

enum DSExplainedTitleStyle {
    case section, caption
}
