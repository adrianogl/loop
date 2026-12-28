import LoopCore
import SwiftUI

struct WeekClosingSummary: View {
    let closing: WeekClosing

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let score = closing.payload.closed.weekScore { WeekClosingScoreBlock(score: score) }
            TrainerWeekLoadBlock(data: WeekClosingText.load(closing))
            WeekClosingNumbers(items: WeekClosingText.numbers(closing.payload.closed), caption: WeekClosingText.percent(closing.payload.closed))
        }
    }
}

struct WeekClosingScoreBlock: View {
    let score: WeeklyEmailWeekScore

    private typealias T = WeekClosingText

    var body: some View {
        HStack(alignment: .center, spacing: DSSpacing.s5) {
            Text("\(score.score)")
                .font(BrandFonts.number(WeekClosingConstants.scoreSize))
                .foregroundStyle(score.aboveExpected ? BrandColors.accent : BrandColors.text)
                .fixedSize()
            VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                Text(T.scoreHeadline(score)).font(.headline).foregroundStyle(BrandColors.text)
                if score.aboveExpected {
                    Text(WeeklyReportConstants.aboveExpected).font(.footnote.weight(.semibold)).foregroundStyle(BrandColors.accent)
                }
                ForEach([T.scoreParts(score), T.scoreHistory(score) ?? ""].filter { !$0.isEmpty }, id: \.self) {
                    Text($0).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, DSSpacing.s4)
        .weekClosingTopLine()
        .accessibilityElement(children: .combine)
    }
}

struct WeekClosingNumbers: View {
    let items: [WeekClosingNumber]
    var caption: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s3)) : AnyLayout(HStackLayout(alignment: .top, spacing: DSSpacing.s3))
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            layout {
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(item.title).font(.footnote).foregroundStyle(BrandColors.dim)
                        (Text(item.value).font(BrandFonts.number(WeekClosingConstants.numberSize)).foregroundStyle(BrandColors.text)
                            + Text(item.suffix).font(.subheadline).foregroundStyle(BrandColors.dim))
                            .lineLimit(1)
                            .minimumScaleFactor(WeekClosingConstants.numberScale)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
            if let caption { Text(caption).font(.footnote).foregroundStyle(BrandColors.dim) }
        }
        .padding(.vertical, DSSpacing.s4)
        .weekClosingTopLine()
    }
}

struct WeekClosingAnalysis: View {
    let sections: [WeeklyEmailSection]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(section.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text).accessibilityAddTraits(.isHeader)
                    Text(section.text.unbrokenPace).font(.callout).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, DSSpacing.s4)
                .weekClosingTopLine()
            }
        }
    }
}

extension View {
    func weekClosingTopLine() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
    }
}
