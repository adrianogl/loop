import Narrative
import SwiftUI
import WorkoutAnalysis

struct WorkoutAnalysisCard: View {
    let summary: WorkoutAnalysisSummary
    let activityId: Int64
    let goalEntries: [WorkoutGoalEntry]
    var aboveExpected: [AboveExpectedSignal] = []
    var plannedMeters: Double?
    @State private var showsAll = false

    private typealias C = WorkoutDetailConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DSSectionTitle(C.analysisTitle)
            if let headline = summary.headline { feedback(headline) }
            if let next = summary.next { nextCard(next) }
            if !aboveExpected.isEmpty {
                AboveExpectedGroup(signals: aboveExpected)
            }
            if summary.entries.isEmpty && aboveExpected.isEmpty {
                Text(C.analysisNone).font(.subheadline).foregroundStyle(BrandColors.dim)
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(visibleEntries.enumerated()), id: \.element.id) { index, entry in
                    if index > 0 { Divider().overlay(BrandColors.line) }
                    row(entry).padding(.vertical, 10)
                }
            }
            if hiddenCount > 0 || showsAll && summary.entries.count > C.visibleAnalysisEntries {
                Button(showsAll ? C.showLess : String(format: C.showMoreFormat, hiddenCount)) {
                    withAnimation(.snappy) { showsAll.toggle() }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.accent)
                .buttonStyle(.plain)
            }
            detailedLink
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var detailedLink: some View {
        NavigationLink {
            DetailedAnalysisView(activityId: activityId, goalEntries: goalEntries, plannedMeters: plannedMeters)
        } label: {
            DSTextLink(title: DetailedScreenConstants.buttonTitle)
        }
        .buttonStyle(.cardLink)
    }

    private var visibleEntries: [AnalysisEntry] {
        showsAll ? summary.entries : Array(summary.entries.prefix(C.visibleAnalysisEntries))
    }

    private var hiddenCount: Int {
        showsAll ? 0 : max(summary.entries.count - C.visibleAnalysisEntries, 0)
    }

    private func feedback(_ headline: String) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(headline)
                .font(.title3.weight(.bold))
                .foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
            if let paragraph = summary.paragraph {
                Text(paragraph)
                    .font(.body)
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: C.feedbackMaxWidth, alignment: .leading)
    }

    private func nextCard(_ next: AnalysisNext) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(next.title).font(.footnote).foregroundStyle(BrandColors.dim)
            Text(next.text).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
        }
        .padding(DSSpacing.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.card, in: .dsInner)
        .accessibilityElement(children: .combine)
    }

    private func row(_ entry: AnalysisEntry) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
            tag(entry.tag).frame(width: C.tagSymbolWidth, alignment: .leading)
            content(entry)
        }
        .accessibilityElement(children: .combine)
    }

    private func content(_ entry: AnalysisEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
            if let evidence = entry.evidence {
                Text(evidence)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(BrandColors.track, in: RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous))
            }
            if let why = entry.why {
                Text(why)
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tag(_ tag: AnalysisTag) -> some View {
        let symbol: (text: String, color: Color, label: String) = switch tag {
        case .fix: (C.tagFixSymbol, BrandColors.attentionText, C.tagFix)
        case .good: (C.tagGoodSymbol, BrandColors.ready, C.tagGood)
        case .expected: (C.tagExpectedSymbol, BrandColors.dim, C.tagExpected)
        }
        return Text(symbol.text)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(symbol.color)
            .accessibilityLabel(symbol.label)
    }
}
