import Charts
import GarminAPI
import SwiftUI
import WorkoutAnalysis

struct CompletedRaceView: View {
    let summary: CompletedRaceSummary
    let model: RaceListModel
    @State private var showsEditor = false
    @State private var showsPicker = false
    @State private var showsShare = false
    @State private var showsChat = false
    @State private var plan: PaceProPlan?
    @State private var planSummaries: [PaceProSummary] = []
    @State private var showsPlanPicker = false
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                if summary.resultSeconds != nil {
                    GoalBulletChart(
                        today: summary.eveSeconds,
                        raceDay: summary.resultSeconds,
                        goal: summary.goalSeconds,
                        todayLabel: RacesConstants.eveShort,
                        raceDayLabel: RacesConstants.resultShort
                    )
                    .padding(.top, DSSpacing.s3)
                }
                if summary.resultSeconds != nil {
                    RaceTextView(summary: summary).padding(.top, DSLaneConstants.groupTop)
                }
                activityLanes
                if !summary.splits.isEmpty {
                    splitsBlock
                }
                if summary.resultSeconds != nil, let comparison = RacePlanComparisonBuilder.build(splits: summary.splits, plan: plan) {
                    DSSectionTitle(RacePlanConstants.title).padding(.top, DSLaneConstants.groupTop).padding(.bottom, DSSpacing.s2)
                    VStack(alignment: .leading, spacing: DSSpacing.s3) {
                        RacePlanCard(comparison: comparison, resultSeconds: summary.resultSeconds, eveSeconds: summary.eveSeconds) { showsPlanPicker = true }
                    }
                }
                DSSectionTitle(RacesConstants.lessonTitle).padding(.top, DSLaneConstants.groupTop).padding(.bottom, DSSpacing.s2)
                if summary.resultSeconds == nil {
                    Text(RacesConstants.lessonNoResult).font(.subheadline).foregroundStyle(BrandColors.dim)
                } else {
                    AnalysisCard(
                        columns: summary.lesson,
                        onDevice: false,
                        title: RacesConstants.lessonTitle,
                        expectedTitle: RacesConstants.lessonNextTitle,
                        showsLabel: false
                    )
                    Button(ShareStudioConstants.raceShareTitle) { showsShare = true }
                        .buttonStyle(.ds(.primary))
                        .padding(.top, DSSpacing.s5)
                    AskIntelligenceLink(title: WorkoutChatConstants.askRace) { showsChat = true }
                        .padding(.top, DSSpacing.s3)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.bottom, 24)
        }
        .background(BrandBackground())
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(RacesConstants.editRace, systemImage: RacesConstants.editSymbol) { showsEditor = true }
                    if summary.resultSeconds != nil {
                        Button(ShareStudioConstants.raceShareTitle, systemImage: RacesConstants.shareSymbol) { showsShare = true }
                    }
                } label: {
                    Image(systemName: RacesConstants.moreSymbol)
                }
                .accessibilityLabel(RacesConstants.moreLabel)
            }
        }
        .dsModal(isPresented: $showsChat) {
            WorkoutChatSheet(activityId: RaceChatContextBuilder.key(summary.info.id), context: RaceChatContextBuilder.completed(summary), store: .races)
                .presentationSizing(.page)
        }
        .dsModal(isPresented: $showsShare) {
            RaceShareView(summary: summary)
        }
        .dsModal(isPresented: $showsEditor) {
            RaceEditorSheet(raceId: summary.info.id)
        }
        .dsModal(isPresented: $showsPlanPicker) {
            RacePlanPickerSheet(summaries: planSummaries, selected: plan?.id) { id in
                PaceProStore().setChoice(id, race: summary.info.id)
                Task { await loadPlan() }
            }
        }
        .task(id: summary.info.id) { await loadPlan() }
        .dsModal(isPresented: $showsPicker) {
            ResultPickerSheet(raceId: summary.info.id, model: model)
        }
    }

    private func loadPlan() async {
        let store = PaceProStore()
        plan = store.cachedPlan(race: summary.info.id, distance: summary.info.distance)
        planSummaries = store.load().summaries
        guard let client = app.garminAccount.client else { return }
        plan = await store.refresh(race: summary.info.id, distance: summary.info.distance, client: client)
        planSummaries = store.load().summaries
    }

    private var header: some View {
        let sentence = RacesText.completedHeadline(summary)
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(RacesText.completedCaption(summary.info))
                .font(.caption).foregroundStyle(BrandColors.dim)
            Text(summary.info.name)
                .font(.headline).foregroundStyle(BrandColors.text)
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                Text(summary.resultSeconds.map(WorkoutFormat.clock) ?? DSTrackOvalConstants.placeholder)
                    .font(BrandFonts.number(RacesConstants.heroNumberSize))
                    .foregroundStyle(BrandColors.text)
                    .lineLimit(1)
                    .minimumScaleFactor(RacesConstants.numberScale)
                if summary.isPR {
                    DSChip(text: RacesConstants.record, tone: .record, style: .solid)
                }
            }
            DSAnswerHeadline(primary: sentence.primary, secondary: sentence.secondary, level: .subpage)
            if summary.resultActivityId == nil {
                Button(RacesConstants.chooseActivity) { showsPicker = true }
                    .buttonStyle(.ds(.primary))
                    .padding(.top, DSSpacing.s2)
            }
        }
    }

    @ViewBuilder
    private var activityLanes: some View {
        if let activityId = summary.resultActivityId {
            DSLaneGroup(title: RacesConstants.activityTitle) {
                if summary.resultIsSuggestion {
                    DSLane(title: RacesConstants.suggestionNote)
                    laneAction(RacesConstants.useSuggestion) { model.linkResult(raceId: summary.info.id, activityId: activityId) }
                    laneAction(RacesConstants.chooseActivity) { showsPicker = true }
                } else {
                    NavigationLink(value: activityId) { DSLaneLink(title: CardLinkConstants.workout) }
                        .buttonStyle(.cardLink)
                    laneAction(RacesConstants.changeActivity) { showsPicker = true }
                    DSLaneAction(title: RacesConstants.unlinkActivity, role: .destructive) { model.unlinkResult(raceId: summary.info.id) }
                }
            }
        }
    }

    private func laneAction(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { DSLaneLink(title: title) }
            .buttonStyle(.cardLink)
    }

    private var splitsBlock: some View {
        let average = summary.splits.map(\.pace).reduce(0, +) / Double(max(summary.splits.count, 1))
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(RacesConstants.splitsDivergingTitle).padding(.top, DSLaneConstants.groupTop)
            Chart(summary.splits) { split in
                BarMark(
                    x: .value("Km", split.index + 1),
                    yStart: .value("Média", average),
                    yEnd: .value("Pace", split.pace)
                )
                .foregroundStyle(split.pace > average ? BrandColors.neutralBar : BrandColors.text)
                .cornerRadius(2)
                RuleMark(y: .value("Média", average))
                    .foregroundStyle(BrandColors.marker)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
            .chartYScale(domain: .automatic(includesZero: false, reversed: true))
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                    AxisValueLabel {
                        if let pace = value.as(Double.self) { Text(WorkoutFormat.clock(pace)).font(.caption2).foregroundStyle(BrandColors.dim) }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 6)) { _ in
                    AxisValueLabel().foregroundStyle(BrandColors.dim)
                }
            }
            .frame(height: RacesConstants.splitsChartHeight)
            Text(String(format: RacesConstants.splitsAverageFormat, WorkoutFormat.clock(average)))
                .font(.caption)
                .foregroundStyle(BrandColors.dim)
        }
    }
}

private struct ResultPickerSheet: View {
    let raceId: UUID
    let model: RaceListModel
    @Environment(\.dismiss) private var dismiss
    @State private var options: [ResultOption]?

    var body: some View {
        DSModalStack {
            Group {
                if let options {
                    if options.isEmpty {
                        Text(RacesConstants.pickerEmpty).foregroundStyle(BrandColors.dim)
                    } else {
                        List(options) { option in
                            Button {
                                model.linkResult(raceId: raceId, activityId: option.activityId)
                                dismiss()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(option.title).foregroundStyle(BrandColors.text)
                                        Text(option.dateText).font(.caption).foregroundStyle(BrandColors.dim)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(option.distanceText).font(BrandFonts.number(17)).foregroundStyle(BrandColors.text)
                                        Text(option.durationText).font(BrandFonts.number(14)).foregroundStyle(BrandColors.dim)
                                    }
                                    if option.isLinked {
                                        Text(DSLaneConstants.checkMark).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.accent)
                                    }
                                }
                            }
                        }
                        .scrollContentBackground(.hidden)
                    }
                } else {
                    BrandLoader(size: .regular)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(BrandBackground())
            .navigationTitle(RacesConstants.pickerTitle)
            .navigationBarTitleDisplayMode(.inline)
            .dsModalCancel(RacesConstants.cancel)
        }
        .task { options = await model.resultOptions(for: raceId) }
    }
}
