import Narrative
import SwiftUI
import WorkoutAnalysis

struct WorkoutAnalysisCard: View {
    let summary: WorkoutAnalysisSummary
    let activityId: Int64
    let goalEntries: [WorkoutGoalEntry]
    var aboveExpected: [AboveExpectedSignal] = []
    var plannedMeters: Double?
    var extraFacts: [String] = []
    @State private var showsAll = false
    @State private var coach: String?
    @State private var isGenerating = false
    @State private var timedOut = false

    private typealias C = WorkoutDetailConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DSSectionTitle(C.analysisTitle)
            if !summary.feedback.isEmpty { feedback }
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
        .task(id: facts) { await generateCoach() }
    }

    private var facts: [String] {
        summary.coachFacts + extraFacts
    }

    private var showsSkeleton: Bool {
        isGenerating && coach == nil && !timedOut
    }

    private func generateCoach() async {
        coach = nil
        timedOut = false
        let facts = facts
        if let cached = await CoachFeedbackCache.shared.cached(for: facts) {
            coach = cached
            return
        }
        guard CoachFeedback.isAvailable else { return }
        isGenerating = true
        let timer = Task {
            try? await Task.sleep(for: .seconds(DetailedScreenConstants.coachTimeoutSeconds))
            if !Task.isCancelled { timedOut = true }
        }
        coach = await CoachFeedbackCache.shared.text(for: facts)
        timer.cancel()
        isGenerating = false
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

    private var feedback: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let coach {
                Text(coach)
                    .font(.body)
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                OnDeviceCaption()
            } else if showsSkeleton {
                GeneratingSkeleton()
            } else {
                ForEach(Array(summary.feedback.enumerated()), id: \.offset) { _, paragraph in
                    Text(paragraph)
                        .font(.body)
                        .foregroundStyle(BrandColors.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: C.feedbackMaxWidth, alignment: .leading)
    }

    private func nextCard(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(C.nextTag).font(.footnote).foregroundStyle(BrandColors.dim)
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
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
            Text(entry.why)
                .font(.caption)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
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
