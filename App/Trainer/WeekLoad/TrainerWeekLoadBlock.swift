import SwiftUI

struct TrainerWeekLoadBlock: View {
    let data: TrainerWeekLoadData

    @State var isExplained = false

    private typealias C = TrainerWeekLoadConstants
    private typealias T = TrainerWeekLoadText

    var body: some View {
        if data.score != nil || data.kilometers != nil {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                numbers
                if isExplained { DSExplanationText(items: ExplanationConstants.trainingLoad) }
                if let score = data.score { bar(score) }
                legend
            }
            .padding(.vertical, DSSpacing.s4)
            .padding(.horizontal, DSLaneConstants.horizontalPadding)
            .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            .accessibilityElement(children: .contain)
        }
    }

    private var numbers: some View {
        HStack(alignment: .lastTextBaseline, spacing: DSSpacing.s3) {
            if let score = data.score {
                stat(C.title, value: "\(score)", suffix: C.scale, alignment: .leading)
            }
            Spacer(minLength: 0)
            if let kilometers = data.kilometers {
                stat(C.volumeTitle, value: kilometers, suffix: T.volumeSuffix(data), alignment: .trailing)
            }
        }
    }

    private func stat(_ title: String, value: String, suffix: String, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            HStack(spacing: DSSpacing.s2) {
                Text(title).font(.footnote).foregroundStyle(BrandColors.dim)
                if title == C.title { DSExplanationButton(subject: title, isOpen: $isExplained) }
            }
            (Text(value).font(BrandFonts.number(C.numberSize)).foregroundStyle(BrandColors.text) + Text(suffix).font(.subheadline).foregroundStyle(BrandColors.dim))
                .lineLimit(1)
                .minimumScaleFactor(C.numberScale)
        }
    }

    private func bar(_ score: Int) -> some View {
        TrainerDifficultySegments(
            score: score, color: BrandColors.text, height: C.barHeight, spacing: C.barSpacing,
            emptyColor: BrandColors.text.opacity(TrainerWeekBoardConstants.loadEmptyOpacity)
        )
        .overlay {
            if let average = data.average {
                GeometryReader { proxy in
                    marker(height: C.markerHeight)
                        .background(Capsule().fill(BrandColors.background).padding(-C.markerHalo))
                        .position(x: T.markerCenter(average: average, width: proxy.size.width), y: proxy.size.height / 2)
                }
                .accessibilityHidden(true)
            }
        }
    }

    private func marker(height: CGFloat) -> some View {
        Capsule().fill(BrandColors.accentFill).frame(width: C.markerWidth, height: height)
    }

    @ViewBuilder
    private var legend: some View {
        if data.score != nil, data.planned != nil || data.average != nil {
            HStack(spacing: DSSpacing.s1) {
                if let planned = data.planned {
                    Text(T.planned(planned) + (data.average == nil ? "" : C.separator))
                }
                if let average = data.average {
                    marker(height: C.legendMarkerHeight).accessibilityHidden(true)
                    Text(T.average(average))
                }
            }
            .font(.footnote)
            .foregroundStyle(BrandColors.dim)
            .lineLimit(1)
            .minimumScaleFactor(C.legendScale)
        }
    }
}
