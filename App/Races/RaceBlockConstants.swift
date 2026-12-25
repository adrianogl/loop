import CoreGraphics

enum RaceBlockConstants {
    static let title = "Até a prova"
    static let unit = "km por semana"
    static let today = "hoje"
    static let race = "prova"
    static let blockFormat = "bloco, %02d/%02d"
    static let dateFormat = "%02d/%02d"
    static let longLegend = "Traço na barra: longão da semana."
    static let spokenDoneFormat = "Quilômetros por semana. Últimas %d semanas entre %@ e %@ km."
    static let spokenProjectedFormat = " Projeção de %@ km por semana até a prova, pela média das últimas 4 semanas."
    static let height: CGFloat = 92
    static let minimumHeight: CGFloat = 3
    static let longHeight: CGFloat = 2
    static let radius: CGFloat = 3
    static let spacing: CGFloat = 3
    static let denseSpacing: CGFloat = 1
    static let denseCount = 30
    static let dash: [CGFloat] = [3, 3]
    static let projectedOpacity = 0.7
    static let beforeBlockOpacity = 0.35
}
