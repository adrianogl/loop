import SwiftUI

enum WorkoutChartConstants {
    static let axisWidth: CGFloat = 42
    static let axisLabelGap: CGFloat = 8
    static let labelRowHeight: CGFloat = 22
    static let numberRowHeight: CGFloat = 20
    static let groupRowHeight: CGFloat = 17
    static let heartRateTopInset: CGFloat = 16
    static let heartRateBottomInset: CGFloat = 10

    static let heightRatio = 0.94
    static let paddingRatio = 0.6
    static let cutPaddingRatio = 0.85
    static let minimumPadding = 22.0
    static let cutMinimumPadding = 16.0
    static let minimumShare = 0.05
    static let lowestTickShare = 0.12
    static let cutLowestTickShare = 0.52
    static let cutThreshold = 0.42
    static let cutShare = 0.3
    static let cutSharePerSecond = 0.005
    static let cutShares = 0.16 ... 0.36
    static let cutRounding = 10.0
    static let tickSteps: [Double] = [5, 10, 15, 30, 60, 120]
    static let largestTickCount = 5
    static let heartRateTickCount = 4

    static let bandOpacity = 0.3
    static let heartRateBandOpacity = 0.12
    static let lineWidth: CGFloat = 1.5
    static let averageWidth: CGFloat = 1.6
    static let averageHalo: CGFloat = 4
    static let heartRateLineWidth: CGFloat = 2
    static let heartRatePadding = 3.0
    static let dotSize: CGFloat = 7
    static let denseDotSize: CGFloat = 4.5
    static let selectedDotSize: CGFloat = 12
    static let dotLabelGap: CGFloat = 3
    static let labelHaloPasses = 3
    static let labelHaloRadius: CGFloat = 1.5
    static let dotLabelSpacing: CGFloat = 34
    static let numberSpacing: CGFloat = 18
    static let numberStep = 5
    static let groupTitleSpacing: CGFloat = 4
    static let cutMarkSize = CGSize(width: 20, height: 4)
    static let cutMarkOffset: CGFloat = 13

    static let targetFormat = "alvo %@"
    static let targetOfFormat = "alvo dos %@ %@"
    static let averageFormat = "média %@"
    static let averageOfFormat = "média dos %@ %@"
    static let zoneBandFormat = "faixa da Z2, %d–%d"
    static let easyNouns: Set<String> = ["rodagem", "longão", "regenerativo"]
    static let easyZone = 2

    static let allFormat = "Os %d %@ ficaram no alvo."
    static let someFormat = "%d de %d %@ no alvo."
    static let noneFormat = "Nenhum %@ no alvo."
    static let singleOnTarget = "No alvo."
    static let fasterFormat = "%@ saiu %d s mais rápido"
    static let slowerFormat = "%@ saiu %d s mais lento"
    static let nextFasterFormat = "%@, %d s mais rápido"
    static let nextSlowerFormat = "%@, %d s mais lento"
    static let fasterCount = ("%d saiu mais rápido", "%d saíram mais rápidos")
    static let slowerCount = ("%d saiu mais lento", "%d saíram mais lentos")
    static let missingCount = ("%d não foi feito", "%d não foram feitos")
    static let averagePaceFormat = "Ritmo médio de %@/km."
    static let heartRateRangeFormat = "A FC foi de %d %@ a %d %@."
    static let steadyHeartRateFormat = "A FC começou e terminou em %d."
    static let singleHeartRateFormat = "FC média de %d."
    static let firstKilometerFormat = "no km %d"
    static let firstOrdinalFormat = "no %dº"
    static let last = "no último"
    static let partFormat = "Na %dª parte (%@), %@"
    static let firstPart = "na 1ª parte"
    static let lastPart = "na última"
    static let article = "O"
    static let listedOutliers = 2
}
