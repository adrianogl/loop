import SwiftUI

struct ForecastDetailHeader: View {
    let isRace: Bool
    let caption: String?
    let value: String
    let sentence: (primary: String, secondary: String?)?

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            if let caption {
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.tight) {
                    if isRace { Image(systemName: EvolutionSummaryConstants.raceSymbol).font(.caption).accessibilityHidden(true) }
                    Text(caption).fixedSize(horizontal: false, vertical: true)
                }
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
                .accessibilityElement(children: .combine)
            }
            Text(value)
                .font(BrandFonts.number(MetricDetailConstants.numberSize))
                .foregroundStyle(BrandColors.text)
                .lineLimit(1)
                .minimumScaleFactor(MetricDetailConstants.numberScale)
            if let sentence {
                DSAnswerHeadline(primary: sentence.primary, secondary: sentence.secondary, level: .subpage)
            }
        }
    }
}
