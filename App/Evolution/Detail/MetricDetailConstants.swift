import Foundation
import Insights

enum MetricDetailConstants {
    static let numberSize: Double = 52
    static let numberScale = 0.6
    static let periodTitle = "No período"
    static let trendLegends: [MetricTrendRule: String] = [
        .runs: "Pontos: cada corrida. Linha: valor do meio dos últimos 28 dias.",
        .threshold: "Pontos: cada treino de limiar. Linha: últimos 8 limiares.",
        .daily: "Pontos: cada dia. Linha: média de 7 dias.",
        .rolling: "Linha: média de 7 dias.",
    ]
    static let normalLegend = "Faixa: o seu normal."
    static let lastYearLegend = "Cinza: ano anterior."
    static let changeFormat = "%@ no período."
    static let averageFormat = "Média %@."
    static let noDataPrimary = "Sem dados suficientes."
    static let loaderTop: CGFloat = 40
    static let loadingOpacity = 0.5
    static let garminLineWidth: CGFloat = 1.5
    static let garminDash: [CGFloat] = [1, 4]
}
