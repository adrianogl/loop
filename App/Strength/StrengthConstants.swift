import Charts
import CoreGraphics
import Insights
import SwiftUI
import LoopCore

enum StrengthConstants {
    static let openSymbol = "chevron.right"
    static let typeKey = "strength_training"
    static let mfitPausesDefaultsKey = "mfitPauses"
    static let programFileName = "strength-mfit.json"
    static let weekdaysDefaultsKey = "strengthWeekdays"
    static let defaultWeekdays = [0, 2, 4]
    static let noWeekday = -1
    static let historyWeeks = 12
    static let volumeWeeks = 6
    static let viewWidth: CGFloat = 724
    static let viewHeight: CGFloat = 1448
    static let backOffset: CGFloat = 724
    static let detailMapHeight: CGFloat = 220
    static let freqHeight: CGFloat = 44
    static let heat: [Color] = [BrandColors.intensityLight, BrandColors.intensityModerate, BrandColors.intensityHard]
    static let bodyPalette: [Color] = [
        BrandColors.accentFill.opacity(0.45), BrandColors.accentFill.opacity(0.75), Color(light: 0x5F8200, dark: 0xC8F05A),
    ]
    static let heatText: [Color] = [BrandColors.text, Color(light: 0x14181C, dark: 0x0D1014), Color(light: 0xF3F4F0, dark: 0x0D1014)]
    static let bigNumberSize: CGFloat = 64
    static let trendWidth: CGFloat = 16
    static let cellSpacing: CGFloat = 4
    static let cellHeight: CGFloat = 28
    static let cellRadius: CGFloat = 6
    static let muscleOff = Color(light: 0xC9CED6, dark: 0x3A4350)
    static let bodySkin = Color(light: 0xE3E6EA, dark: 0x262E38)
    static let skinSlugs: Set<String> = ["head", "hair", "neck", "hands", "feet", "ankles", "knees"]
    static let slugGroups: [String: MuscleGroup] = [
        "chest": .chest, "obliques": .obliques, "abs": .abs, "biceps": .biceps, "triceps": .triceps, "forearm": .forearms,
        "deltoids": .shoulders, "trapezius": .traps, "upper-back": .lats, "lower-back": .lowerBack, "gluteal": .glutes,
        "quadriceps": .quads, "hamstring": .hamstrings, "adductors": .adductors, "calves": .calves, "tibialis": .calves,
    ]
    static let volumeGroups: [MuscleGroup] = [.glutes, .quads, .hamstrings, .calves, .chest, .lats, .shoulders, .abs]
    static let secondsPerMinute = 60.0
    static let groupTotalsLimit = 8
    static let evolutionGroupsLimit = 5
    static let reportGroupsLimit = 3
    static let loadsCardLimit = 3
    static let watchLoadsWeeks = 8
    static let watchLoadsPerLoad = 8
    static let recordNoticeDays = 2
    static let recordLink = "loop://evolucao"
    static let recordNotifiedKey = "strengthRecordsNotified"
    static let recordIdPrefix = "strength-record-"
    static let sparkWidth: CGFloat = 84
    static let sparkLineHeight: CGFloat = 26
    static let loadChartHeight: CGFloat = 200
    static let chartSymbols: [BasicChartSymbolShape] = [.circle, .square, .triangle, .diamond]
    static let workoutSymbols = ["circle.fill", "square.fill", "triangle.fill", "diamond.fill"]
    static let pointSize: CGFloat = 60
    static let recordDash: [CGFloat] = [4, 3]
    static let changeWidth: CGFloat = 52
    static let syntheticIdFactor: Int64 = 100_000
    static let syntheticEpoch = Day(year: 2000, month: 1, day: 1)
}
