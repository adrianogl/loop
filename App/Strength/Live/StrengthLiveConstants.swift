import Foundation

enum StrengthLiveConstants {
    static let sessionFile = "strength-live-session.json"
    static let plansFile = "strength-live-plans-v2.json"
    static let plansKeptDays = 3
    static let nextLoadsFile = "strength-next-loads.json"
    static let bodyweightFile = "strength-bodyweight.json"
    static let phoneEventPrefix = "iphone-"
    static let resyncInterval: TimeInterval = 30
    static let nextSearchDays = 14
    static let staleAfter: TimeInterval = 4 * 60 * 60
    static let uploadWindow: TimeInterval = 24 * 60 * 60
    static let activitiesQuery = "?start=0&limit=10"
    static let noticeSeconds: Duration = .seconds(4)
    static let highlightSeconds: Duration = .seconds(2)
    static let commandTimeout: Duration = .seconds(8)
    static let uploadRetries: [Duration] = [.seconds(60), .seconds(120), .seconds(300)]
}

enum StrengthLiveViewConstants {
    static let titleSize: CGFloat = 32
    static let statSize: CGFloat = 22
    static let restSize: CGFloat = 28
    static let doneSize: CGFloat = 17
    static let planSize: CGFloat = 15
    static let numberWidth: CGFloat = 36
    static let markerWidth: CGFloat = 22
    static let lastWidth: CGFloat = 64
    static let barHeight: CGFloat = 5
    static let rowPadding: CGFloat = 8
    static let restBoxOpacity: Double = 0.12
    static let pendingOpacity: Double = 0.55
    static let cardSpacing: CGFloat = 12
    static let check = "✓"
    static let sheetHeight: CGFloat = 260
    static let weightSheetHeight: CGFloat = 460
    static let correctSheetHeight: CGFloat = 440
    static let editSymbol = "slider.horizontal.3"
    static let weightStep = 2.5
    static let stepperSize: CGFloat = 44
    static let dotSize: CGFloat = 8
    static let doingSize: CGFloat = 18
    static let toastBottom: CGFloat = 96
    static let later = "↻"
    static let volumeSize: CGFloat = 56
    static let sheetHeadlineSize: CGFloat = 22
    static let stepperValueSize: CGFloat = 56
    static let compactValueSize: CGFloat = 32
    static let stepperUnitSize: CGFloat = 24
    static let minusSymbol = "minus"
    static let plusSymbol = "plus"
    static let scopeOptions = [DSSegmentOption(value: false, title: StrengthLiveText.remainingShort), DSSegmentOption(value: true, title: StrengthLiveText.nextScope)]
}

enum StrengthWatchCardConstants {
    static let dialSize: CGFloat = 40
    static let dotSize: CGFloat = 8
    static let ringWidth: CGFloat = 2
    static let hintOpacity: Double = 0.10
    static let buttonHeight: CGFloat = 40
}
