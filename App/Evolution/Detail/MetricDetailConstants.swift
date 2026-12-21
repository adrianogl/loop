import Foundation

enum MetricDetailConstants {
    static let numberSize: Double = 52
    static let numberScale = 0.6
    static let periodTitle = "No período"
    static let legend = "linha: média de 7 dias · faixa: mín–máx · tracejada: projeção · cinza: ano anterior"
    static let legendWithGarmin = "linha: média de 7 dias · faixa: mín–máx · tracejada: projeção · pontilhada: Garmin · cinza: ano anterior"
    static let changeFormat = "%@ no período."
    static let averageFormat = "Média %@."
    static let garminFormat = "Garmin prevê %@."
    static let noDataPrimary = "Sem dados suficientes."
    static let projectionOpacity = 0.7
    static let projectionDash: [CGFloat] = [6, 4]
    static let garminLineWidth: CGFloat = 1.5
    static let garminDash: [CGFloat] = [1, 4]
}
