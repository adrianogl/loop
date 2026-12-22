import SwiftUI

struct SummaryHeadline: View {
    let title: String
    var score: Int?
    var result: String?
    var perfectLine: String?
    var freeRunHeadline: FreeRunHeadline?

    private typealias C = SummaryHeaderConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            if isPerfect { DSChip(text: C.perfectChip, tone: .accent, style: .solid) }
            if let freeRunHeadline {
                DSAnswerHeadline(primary: freeRunHeadline.primary, secondary: freeRunHeadline.secondary)
            } else {
                DSAnswerHeadline(primary: SummaryHeaderText.sentence(title), secondary: isPerfect ? perfectText : result)
            }
        }
    }

    private var isPerfect: Bool { (score ?? 0) >= ScoreConstants.perfectScore }

    private var perfectText: String {
        [ScoreConstants.perfectTitle + C.period, perfectLine].compactMap { $0 }.joined(separator: " ")
    }
}
