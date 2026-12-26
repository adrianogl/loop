import Insights
import SwiftUI
import WorkoutAnalysis

struct WorkoutRunPage: View {
    let model: WorkoutDetailModel
    let summary: WorkoutSummary
    var planned: TrainerWorkout?
    var difficulty: TrainerWorkoutDifficulty?
    var next: TrainerWorkout?
    var goalEntries: [WorkoutGoalEntry] = []
    var stops: [WorkoutStop] = []
    var planTable: PlanDoneTable?
    var garminMeters: Double?
    var savedCourseName: String?
    var showsPlanLink = false
    let width: CGFloat
    var onSaveCourse: () -> Void = {}
    var onAsk: () -> Void = {}
    var onScroll: (WorkoutDetailSection) -> Void = { _ in }

    @Environment(AppModel.self) private var app: AppModel?
    @State private var opened: WrittenSummary?

    private typealias C = WorkoutDetailConstants

    var body: some View {
        let blocksResult = SummaryHeaderText.blocksResult(model.blocks)
        let effortHeadline = model.effort.flatMap(SessionEffortText.headline)
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            SummaryHeadline(
                title: SummaryHeaderText.doneTitle(summary.title, meters: model.meters, hasPrescription: model.hasPrescription), score: model.score?.value,
                result: blocksResult ?? effortHeadline ?? model.evolutionText, perfectLine: model.perfectLine, freeRunHeadline: model.freeRunHeadline
            )
            SummaryHeader(
                summary: summary, weather: model.weather, score: model.score?.value, scorePending: model.scorePending, withoutWind: model.scoreWithoutWind,
                activityId: model.activityId, isFreeRun: model.isFreeRun, difficulty: difficulty, plannedMeters: plannedMeters, isInPlan: planned != nil, scoreRows: model.scoreRows,
                showsLoad: planTable?.showsLoad != true, readiness: planTable == nil ? nil : model.readiness, width: width
            )
            WorkoutBarsChart(sections: model.sections, height: isWide ? WorkoutBarConstants.regularHeight : WorkoutBarConstants.compactHeight)
                .padding(.vertical, DSSpacing.s2)
            DSTwoColumns {
                analysis
                planLink
                if groups.count > 1, !isWide { groupChips }
                blocksGroup
            } trailing: {
                effectGroup(showsHeadline: model.freeRunHeadline != nil || (blocksResult != nil && model.effort?.kind != .differentBlocks))
                routeGroup
                historyGroup
                if model.chatContext != nil { AskIntelligenceLink(title: WorkoutChatConstants.ask, isPrimary: true, action: onAsk) }
            }
        }
    }

    private var plannedMeters: Double? { planned?.totalMeters ?? garminMeters }
    private var isWide: Bool { width >= DSTwoColumnsConstants.minimumWidth }

    @ViewBuilder
    private var analysis: some View {
        let list = model.topics(plannedMeters: plannedMeters)
        let current = app?.narratives.summary(model.activityId) ?? WrittenSummary(activityId: model.activityId)
        let written = opened?.activityId == model.activityId ? opened ?? current : current
        WorkoutAnalysisCard(
            topics: written.topics(list.topics), more: list.more.map { WrittenTopic(topic: $0, source: .app) }, next: model.analysisSummary(next: next).next, activityId: model.activityId, goalEntries: goalEntries,
            plannedMeters: plannedMeters, isByBlock: model.sections.contains { $0.kind == .repeats }
        )
        .onAppear { opened = current }
        .task(id: WrittenSummaryKey(activityId: model.activityId, isReady: model.scorePending == nil)) {
            guard model.scorePending == nil else { return }
            app?.narratives.request([model.activityId])
        }
        if !model.freeRunLanes.isEmpty { FreeRunEfficiencyCard(lanes: model.freeRunLanes) }
    }

    @ViewBuilder
    private var planLink: some View {
        if showsPlanLink, let planned {
            DSLaneGroup {
                NavigationLink { TrainerDayView(iso: planned.day.iso) } label: { DSLaneLink(title: WorkoutPrescriptionText.dayLink) }
                    .buttonStyle(.cardLink)
            }
        }
    }

    private var groups: [WorkoutDetailSection] {
        var groups: [WorkoutDetailSection] = []
        if !model.blocks.isEmpty || model.structureMissing { groups.append(.blocks) }
        if hasEffect { groups.append(.effortGroup) }
        if hasRoute { groups.append(.routeGroup) }
        if hasHistory { groups.append(.historyGroup) }
        return groups
    }

    private var hasZones: Bool { model.effort != nil || model.ruler != nil || !model.zoneShares.isEmpty }
    private var hasEffect: Bool { hasZones || model.trainingEffect != nil || planTable != nil }
    private var hasRoute: Bool { !model.route.isEmpty || model.courseReview != nil || !stops.isEmpty }
    private var hasComparison: Bool { model.comparison != nil && !model.comparisonRows.isEmpty }
    private var hasHistory: Bool { hasComparison || !goalEntries.isEmpty || !model.recordHits.isEmpty }

    private var groupChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: C.chipSpacing) {
                ForEach(groups, id: \.rawValue) { group in
                    DSFilterChip(title: group == .blocks && !model.hasPrescription ? C.sectionSplits : C.groupChips[group] ?? "") { onScroll(group) }
                }
            }
        }
        .scrollClipDisabled()
    }

    @ViewBuilder
    private var blocksGroup: some View {
        if !model.blocks.isEmpty || model.structureMissing {
            groupTitle(model.hasPrescription ? C.sectionBlocks : C.sectionSplits).id(WorkoutDetailSection.blocks)
        }
        if model.structureMissing {
            DSStatusLine(tone: .attention, title: C.structureMissingTitle, text: C.structureMissingText)
        }
        if !model.blocks.isEmpty {
            BlocksSection(blocks: model.blocks, sections: model.sections, showsTarget: model.hasPrescription, workoutName: model.workoutName)
        }
    }

    @ViewBuilder
    private func effectGroup(showsHeadline: Bool) -> some View {
        if hasEffect {
            VStack(alignment: .leading, spacing: planTable == nil ? C.sharedRuleSpacing : 0) {
                Group {
                    if let planTable {
                        PlanDoneSection(table: planTable)
                    } else if let effect = model.trainingEffect {
                        TrainingEffectCard(effect: effect)
                    } else {
                        DSSectionTitle(C.effectTitle)
                    }
                }
                .id(WorkoutDetailSection.effortGroup)
                if hasZones { zonesFold(showsHeadline: showsHeadline) }
            }
        }
    }

    private func zonesFold(showsHeadline: Bool) -> some View {
        DSFold(title: SessionEffortConstants.zonesDisclosure) {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                if let effort = model.effort { SessionEffortSection(review: effort, showsHeadline: showsHeadline) }
                if model.ruler != nil || !model.zoneShares.isEmpty {
                    DSSectionTitle(C.sectionZones)
                    if let ruler = model.ruler {
                        ZoneRuler(data: ruler)
                    } else {
                        ZonesBar(shares: model.zoneShares)
                    }
                }
            }
        }
        .id(WorkoutDetailSection.zones)
    }

    @ViewBuilder
    private var routeGroup: some View {
        if hasRoute {
            groupTitle(C.groupRoute, trailing: RouteStopsText.summary(RouteStopsText.unplanned(stops))).id(WorkoutDetailSection.routeGroup)
            if model.route.isEmpty {
                RouteStopsList(stops: stops)
            } else {
                RouteMapView(
                    route: model.route, altitude: model.altitude, meters: model.meters, stops: stops, savedCourseName: savedCourseName,
                    onSaveCourse: model.track.count > 1 ? onSaveCourse : nil
                )
                .id(WorkoutDetailSection.route)
            }
            if let review = model.courseReview {
                DSSectionTitle(CourseReviewText.section)
                CourseTargetsCard(review: review)
            }
        }
    }

    @ViewBuilder
    private var historyGroup: some View {
        if hasHistory {
            groupTitle(C.groupHistory).id(WorkoutDetailSection.historyGroup)
            if !goalEntries.isEmpty { WorkoutGoalCard(entries: goalEntries) }
            if !model.recordHits.isEmpty {
                DSSectionTitle(RecordText.section(model.recordHits.count))
                WorkoutRecordsCard(hits: model.recordHits, steps: model.recordSteps, activityId: model.activityId)
            }
            if hasComparison {
                DSSectionTitle(C.sectionComparison).id(WorkoutDetailSection.comparison)
                ComparisonSection(
                    title: C.comparisonHeader, rows: model.comparisonRows, evolution: model.evolutionText, evolutionOnDevice: model.reading.evolutionOnDevice,
                    notice: model.comparisonNotice, showsTarget: model.hasPrescription
                )
            }
        }
    }

    private func groupTitle(_ title: String, trailing: String? = nil) -> some View {
        DSSectionTitle(title, trailing: trailing).padding(.top, DSSpacing.s2)
    }
}
