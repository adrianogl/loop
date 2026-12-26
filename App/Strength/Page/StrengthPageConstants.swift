import SwiftUI

enum StrengthPageConstants {
    static let wideWidth: CGFloat = 680
    static let columnSpacing: CGFloat = 32
    static let leadingShare: CGFloat = 1.25 / 2.25
    static let sectionTitleSize: CGFloat = 20
    static let indexWidth: CGFloat = 26
    static let doseSize: CGFloat = 21
    static let rowMinHeight: CGFloat = 52
    static let groupedRowMinHeight: CGFloat = 44
    static let rowPadding: CGFloat = 9
    static let markWidth: CGFloat = 12
    static let tileMaxWidth: CGFloat = 72
    static let tileMinWidth: CGFloat = 64
    static let tileValueSize: CGFloat = 18
    static let tileBorder: CGFloat = 1.5
    static let tileDash: [CGFloat] = [4, 3]
    static let legendSize: CGFloat = 10
    static let legendRadius: CGFloat = 3
    static let fitLegendSize: CGFloat = 12
    static let fitLegendRadius: CGFloat = 4
    static let topicMarkWidth: CGFloat = 18
    static let muscleNameWidth: CGFloat = 96
    static let muscleCountWidth: CGFloat = 70
    static let muscleBarHeight: CGFloat = 6
    static let muscleBarGap: CGFloat = 3
    static let maximumTopics = 4
    static let namedExercises = 2
    static let compactColumnsWithSets = 3
    static let compactColumnsWithoutSets = 2
    static let plainDosePattern = #"^\s*(\d+)(?:\s*(?:a|á|à|-|–)\s*(\d+))?\s*(rep\w*|repeti\w*|seg\w*|s)\.?\s*$"#
    static let feminineNames: Set<String> = [
        "abdução", "abertura", "adução", "barra", "cadeira", "caminhada", "corda", "elevação", "extensão", "flexão", "flexora", "extensora", "hiperextensão",
        "mesa", "mobilidade", "panturrilha", "passada", "ponte", "prancha", "puxada", "remada", "rodinha", "rosca", "rotação", "subida", "torção",
    ]
    static let workoutTitlePrefix = "Treino "
}
