import Insights
import SwiftUI

private typealias C = StrengthPageConstants
private typealias T = StrengthPageText

struct StrengthPageScroll<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content
    @State private var width: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s5) {
                content(width >= C.wideWidth)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

struct StrengthPageHeader: View {
    let heading: StrengthPageHeading

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            DSAnswerHeadline(primary: heading.title, secondary: heading.subtitle)
            Text(heading.origin).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct StrengthSection<Content: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            (Text(title).foregroundStyle(BrandColors.text) + Text(detail.map { " " + $0 } ?? "").foregroundStyle(BrandColors.dim))
                .font(BrandFonts.display(C.sectionTitleSize))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StrengthExercisesSection: View {
    let title: String
    let groups: [StrengthPageGroup]
    var note: String?
    var showsFitLegend = false
    let onOpen: (StrengthPageRow) -> Void
    var onSwap: ((StrengthPageRow) -> Void)?
    var onCorrect: ((StrengthPageRow, Int) -> Void)?

    var body: some View {
        StrengthSection(title: title) {
            if let note { StrengthNote(text: note) }
            if showsFitLegend { StrengthFitLegend() }
            if onCorrect != nil { StrengthNote(text: T.correctHint) }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(groups) { group in
                    StrengthGroupView(group: group, onOpen: onOpen, onSwap: onSwap, onCorrect: onCorrect)
                }
            }
        }
    }
}

struct StrengthNote: View {
    let text: String

    var body: some View {
        Text(text).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
    }
}

struct StrengthGroupView: View {
    let group: StrengthPageGroup
    let onOpen: (StrengthPageRow) -> Void
    var onSwap: ((StrengthPageRow) -> Void)?
    var onCorrect: ((StrengthPageRow, Int) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let header = group.header {
                StrengthNote(text: header)
                    .padding(.leading, C.indexWidth + DSSpacing.s2)
                    .padding(.top, C.rowPadding)
            }
            ForEach(group.rows) { row in
                StrengthExerciseRow(
                    row: row, isGrouped: group.header != nil, onOpen: { onOpen(row) }, onSwap: onSwap.map { swap in { swap(row) } },
                    onCorrect: onCorrect.map { correct in { correct(row, $0) } }
                )
            }
        }
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
    }
}

struct StrengthExerciseRow: View {
    let row: StrengthPageRow
    var isGrouped = false
    let onOpen: () -> Void
    var onSwap: (() -> Void)?
    var onCorrect: ((Int) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Button(action: onOpen) { summary }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(format: ExerciseDetailText.openFormat, row.name))
                    .accessibilityValue(([row.dose, row.load].compactMap { $0 } + row.captions).joined(separator: ", "))
                if let onSwap {
                    Button(action: onSwap) {
                        Text(T.swapMark).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.dim)
                            .frame(width: ExerciseDetailConstants.minTarget, height: ExerciseDetailConstants.minTarget, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(format: TrainerStrengthText.swapTitleFormat, row.name))
                }
            }
            if let emptySets = row.emptySets { StrengthNote(text: emptySets).padding(.leading, indent).padding(.bottom, DSSpacing.s2) }
            if !row.tiles.isEmpty { tiles }
        }
    }

    private var indent: CGFloat { C.indexWidth + DSSpacing.s2 }

    private var summary: some View {
        HStack(spacing: DSSpacing.s2) {
            Text("\(row.number)").font(.subheadline.monospacedDigit()).foregroundStyle(BrandColors.dim).frame(width: C.indexWidth, alignment: .leading)
            VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                Text(row.name).font(.callout).foregroundStyle(BrandColors.text)
                ForEach(row.captions, id: \.self) { Text($0).font(.footnote).foregroundStyle(BrandColors.dim) }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: DSSpacing.s2)
            VStack(alignment: .trailing, spacing: 0) {
                Text(row.dose).font(BrandFonts.number(C.doseSize)).foregroundStyle(BrandColors.text)
                if let load = row.load { Text(load).font(.footnote).foregroundStyle(BrandColors.dim) }
            }
            .lineLimit(1)
            .fixedSize()
            if onSwap == nil {
                Text(T.openMark).font(.callout).foregroundStyle(BrandColors.dim).frame(width: C.markWidth, alignment: .trailing).accessibilityHidden(true)
            }
        }
        .padding(.vertical, isGrouped ? DSSpacing.s1 : C.rowPadding)
        .frame(minHeight: isGrouped ? C.groupedRowMinHeight : C.rowMinHeight)
        .contentShape(Rectangle())
    }

    private var tiles: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: C.tileMinWidth, maximum: C.tileMaxWidth), spacing: DSSpacing.tight)], alignment: .leading, spacing: DSSpacing.tight) {
            ForEach(row.tiles) { tile in
                if let onCorrect {
                    Button { onCorrect(tile.id) } label: { StrengthSetTileView(tile: tile) }.buttonStyle(.plain)
                } else {
                    StrengthSetTileView(tile: tile)
                }
            }
        }
        .padding(.leading, indent)
        .padding(.bottom, DSSpacing.s2)
    }
}

struct StrengthSetTileView: View {
    let tile: StrengthSetTile

    var body: some View {
        VStack(spacing: 0) {
            Text(tile.value).font(BrandFonts.number(C.tileValueSize)).foregroundStyle(BrandColors.text)
            Text(tile.load).font(.caption).foregroundStyle(BrandColors.dim)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.vertical, DSSpacing.tight)
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity)
        .background { StrengthFitShape(fit: tile.fit, radius: DSRadius.small) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tile.label)
    }
}

struct StrengthFitShape: View {
    let fit: StrengthSetFit?
    let radius: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        switch fit {
        case .above: shape.strokeBorder(BrandColors.accent, lineWidth: C.tileBorder)
        case .below: shape.strokeBorder(BrandColors.accent, style: StrokeStyle(lineWidth: C.tileBorder, dash: C.tileDash))
        case .asPlanned, nil: shape.fill(BrandColors.track)
        }
    }
}

struct StrengthFitLegend: View {
    var body: some View {
        HStack(spacing: DSSpacing.s5) {
            ForEach([StrengthSetFit.asPlanned, .above, .below], id: \.self) { fit in
                HStack(spacing: DSSpacing.tight) {
                    StrengthFitShape(fit: fit, radius: C.fitLegendRadius).frame(width: C.fitLegendSize, height: C.fitLegendSize)
                    Text(T.legend(fit))
                }
            }
        }
        .font(.footnote)
        .foregroundStyle(BrandColors.dim)
        .accessibilityHidden(true)
    }
}

struct StrengthMusclesOverviewSection: View {
    let muscles: StrengthMuscleOverview

    var body: some View {
        if !muscles.totals.isEmpty {
            let maximum = Int((muscles.totals.map(\.sets).max() ?? 0).rounded(.up))
            StrengthSection(title: T.musclesTitle, detail: T.legSets(muscles)) {
                BodyMapView(levels: muscles.levels, height: StrengthConstants.detailMapHeight)
                BodyMapLegend()
                VStack(spacing: DSSpacing.s3) {
                    ForEach(muscles.totals) { total in
                        HStack(spacing: DSSpacing.s3) {
                            Text(StrengthText.groupName(total.group)).foregroundStyle(BrandColors.text).frame(width: C.muscleNameWidth, alignment: .leading)
                            StrengthMuscleBar(sets: total.sets, maximum: maximum)
                            Text(T.muscleSets(total.sets)).foregroundStyle(BrandColors.dim).frame(width: C.muscleCountWidth, alignment: .trailing)
                        }
                        .font(.subheadline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, DSSpacing.s2)
                if muscles.unmappedSets > 0 { StrengthNote(text: T.unmapped(muscles.unmappedSets)) }
            }
        }
    }
}

struct StrengthMuscleBar: View {
    let sets: Double
    let maximum: Int

    var body: some View {
        HStack(spacing: C.muscleBarGap) {
            ForEach(0..<max(maximum, 1), id: \.self) { index in
                Capsule().fill(BrandColors.track)
                    .overlay {
                        GeometryReader { proxy in
                            Rectangle().fill(BrandColors.accentFill).frame(width: proxy.size.width * min(max(sets - Double(index), 0), 1))
                        }
                    }
                    .clipShape(Capsule())
            }
        }
        .frame(height: C.muscleBarHeight)
        .accessibilityHidden(true)
    }
}

struct StrengthTopicsSection: View {
    let topics: [SummaryTopic]

    var body: some View {
        StrengthSection(title: T.summaryTitle) {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                ForEach(Array(topics.enumerated()), id: \.offset) { _, topic in
                    HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                        Text(mark(topic.mark)).font(.callout.bold())
                            .foregroundStyle(topic.mark == .attention ? BrandColors.attentionText : BrandColors.accent)
                            .frame(width: C.topicMarkWidth, alignment: .leading)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(topic.title).font(.callout.bold()).foregroundStyle(BrandColors.text)
                            Text(topic.detail).font(.subheadline).foregroundStyle(BrandColors.dim)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func mark(_ mark: SummaryTopicMark) -> String {
        switch mark {
        case .good: "✓"
        case .standout: T.risingMark
        case .attention: "!"
        }
    }
}

struct StrengthNextSection: View {
    let title: String
    let rows: [StrengthNextRow]

    var body: some View {
        StrengthSection(title: title) {
            VStack(spacing: 0) {
                ForEach(rows) { row in
                    HStack(spacing: DSSpacing.s2) {
                        Text(row.name).foregroundStyle(BrandColors.text)
                        Spacer(minLength: DSSpacing.s2)
                        Text(row.value).fontWeight(.semibold).foregroundStyle(BrandColors.text).monospacedDigit()
                    }
                    .font(.subheadline)
                    .frame(minHeight: C.groupedRowMinHeight)
                    .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(row.label)
                }
            }
        }
    }
}
