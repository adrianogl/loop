import Insights
import SwiftUI

struct TrainerCycleView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var editor: TrainerCycleEditor?
    @State private var textSource: PageSource?

    private var model: TrainerModel { app.trainer }

    var body: some View {
        ScrollView {
            if let plan = model.plan, let review = model.closedCycleReview {
                TrainerCycleContent(
                    plan: plan, review: review, ended: model.cycleEnded,
                    onSuggestion: { open(suggested: true) },
                    onOther: { open(suggested: false) },
                    extraDay: model.extraDay,
                    onKeepDays: { model.keepDays() },
                    onMoreDays: { open(suggested: true, days: model.extraDay?.preference) },
                    renewal: model.cycleReview == nil ? plan.cycleRecords.last : nil,
                    texts: texts
                )
                .task(id: review) { await write(review) }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            } else {
                Text(TrainerCycleText.unavailable)
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.dim)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, BrandConstants.screenPadding)
                    .padding(.top, 8)
            }
        }
        .background(BrandBackground())
        .navigationTitle(TrainerCycleText.analysisTitle)
        .navigationBarTitleDisplayMode(.inline)
        .dsModal(item: $editor, onDismiss: leaveWhenGone) { editor in
            TrainerNewPlanView(isEditing: editor.isEditing, suggestedVolumes: editor.volumes, suggestedDays: editor.days)
        }
        .onAppear { model.markCycleSeen() }
        .onChange(of: model.closedCycleReview == nil) { _, gone in
            if gone, editor == nil { dismiss() }
        }
    }

    private var texts: [WrittenText] {
        guard let textSource else { return [] }
        let page = app.pages.written(textSource)
        return textSource.parts.compactMap { page.parts[$0.key] }
    }

    private func write(_ review: TrainerCycleReview) async {
        let source = await app.cycleSource(review)
        guard !Task.isCancelled else { return }
        textSource = source
        await app.pages.open(source)
    }

    private func leaveWhenGone() {
        if model.closedCycleReview == nil { dismiss() }
    }

    private func open(suggested: Bool, days: TrainerDayPreference? = nil) {
        let volumes = suggested ? model.suggestedVolumes() : model.cycleEnded ? model.cycleVolumes() : nil
        editor = TrainerCycleEditor(isEditing: !model.cycleEnded, start: volumes?.start, peak: volumes?.peak, days: days)
    }
}

struct TrainerCycleContent: View {
    let plan: TrainerPlan
    let review: TrainerCycleReview
    let ended: Bool
    let onSuggestion: () -> Void
    let onOther: () -> Void
    var extraDay: TrainerExtraDay?
    var onKeepDays: () -> Void = {}
    var onMoreDays: () -> Void = {}
    var renewal: TrainerCycleRecord?
    var texts: [WrittenText] = []
    @State private var showsRule = false

    private var dated: Bool { plan.target.date != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let value = TrainerCycleText.resultValue(review, goalMeters: plan.target.distanceMeters) {
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
                        Text(value).font(BrandFonts.number(TrainerGoalConstants.numberSize)).foregroundStyle(BrandColors.text)
                            .lineLimit(1).minimumScaleFactor(TrainerGoalConstants.scale)
                        if let caption = TrainerCycleText.resultCaption(review, goalMeters: plan.target.distanceMeters) {
                            Text(caption).font(.footnote).foregroundStyle(BrandColors.dim)
                        }
                    }
                    let banner = TrainerAdjustText.headline(TrainerCycleText.banner(review, dated: dated))
                    DSAnswerHeadline(primary: banner.primary, secondary: banner.secondary, level: .subpage)
                }
            }
            WrittenTextView(title: WrittenViewConstants.coachTitle, texts: texts).padding(.top, texts.isEmpty ? 0 : DSSpacing.s4)
            DSSectionTitle(TrainerCycleText.nextTitle).padding(.top, DSSpacing.s4)
            if let renewal {
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    Text(TrainerCycleText.verdictTitle(review.verdict)).font(.headline).foregroundStyle(BrandColors.text)
                    Text(renewal.reason).font(.footnote).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
                    TrainerKeepPeakButton()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .brandCard()
            } else {
                TrainerCycleSuggestionCard(review: review, ended: ended, onSuggestion: onSuggestion, onOther: onOther)
            }
            if let extraDay {
                TrainerExtraDayCard(suggestion: extraDay, currentRuns: plan.dayPreference.runs, keep: onKeepDays, review: onMoreDays)
            }
            if !review.weeks.isEmpty {
                TrainerCycleVolumeSection(review: review)
                TrainerCycleKeySection(review: review)
            }
            TrainerCycleBodySection(review: review)
            if !review.predictions.isEmpty {
                TrainerCycleFormSection(predictions: review.predictions)
            }
            rule
        }
    }

    private var rule: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Button { withAnimation { showsRule.toggle() } } label: {
                DSLane(title: TrainerCycleText.ruleTitle, detail: TrainerCycleText.ruleSubtitle) {
                    CardDisclosure(expanded: showsRule)
                }
            }
            .buttonStyle(.cardLink)
            if showsRule {
                ForEach(TrainerCycleText.ruleLines, id: \.self) { line in
                    Text(line).font(.footnote).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.top, DSSpacing.s4)
    }
}
