import CoreGraphics

enum WrittenViewConstants {
    static let textMaxWidth: CGFloat = 720
    static let coachTitle = "Texto do treinador"
    static let perKilometer = "/km"
    static let stepFormat = "%d."
    static let phasesTitle = "Trecho a trecho"
    static let phasesCaption = "barra mais alta é mais rápida"
    static let phasesGoalFormat = "barra mais alta é mais rápida · linha é o ritmo da meta, %@"
    static let phaseRangeFormat = "km %d a %d"
    static let phaseSingleFormat = "km %d"
    static let phaseClimbFormat = " · %d m de subida"
    static let raceZone = 4
    static let chartHeight: CGFloat = 96
    static let barRadius: CGFloat = 2
    static let barFloorShare = 0.35
    static let kilometerLabel = "Km"
    static let paceLabel = "Ritmo"
    static let maxKilometerTicks = 10
}
