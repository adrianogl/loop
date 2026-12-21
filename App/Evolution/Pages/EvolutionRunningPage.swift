import Insights
import SwiftUI

struct EvolutionRunningPage: View {
    let model: EvolutionModel
    @Environment(AppModel.self) private var app
    @SceneStorage(EvolutionRunningConstants.groupStorageKey) private var selectedGroupTitle = EvolutionConstants.metricGroups.first?.title ?? ""

    private typealias C = EvolutionRunningConstants
    private typealias T = EvolutionRunningText

    private var groups: [MetricGroup] { MetricGroup.available(in: model.cardData, loading: model.isLoadingCards) }
    private var group: MetricGroup? {
        MetricGroup.selected(selectedGroupTitle, in: groups).map { $0.available(in: model.cardData) ?? $0 }
    }
    private var isPredictions: Bool { group?.title == EvolutionConstants.predictionsGroupTitle }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                chips
                if model.cardData.isEmpty && model.isLoadingCards {
                    DSLoadingState(title: EvolutionConstants.loadingCards)
                } else if let group {
                    VStack(alignment: .leading, spacing: 0) {
                        if isPredictions { predictions(group) } else { metrics(group) }
                    }
                    .opacity(model.isLoadingCards ? 0.5 : 1)
                }
                if !isPredictions {
                    ZoneWeeksCard(weeks: model.zoneWeeks).padding(.top, DSSpacing.s2)
                    HeatmapCard(columns: model.heatmapColumns).padding(.top, DSSpacing.s2)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .navigationTitle(C.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { EvolutionPeriodMenu(model: model) }
        }
    }

    private var chips: some View {
        DSFlowLayout(spacing: EvolutionConstants.groupChipSpacing) {
            ForEach(groups) { item in
                DSFilterChip(title: item.title, isSelected: item.title == group?.title) {
                    selectedGroupTitle = item.title
                }
            }
        }
    }

    @ViewBuilder
    private func metrics(_ group: MetricGroup) -> some View {
        if let featured = group.kinds.first, let card = model.cardData[featured] {
            NavigationLink(value: EvolutionRoute.metric(featured)) {
                featuredBlock(kind: featured, card: card, sentence: (T.sentence(kind: featured, stats: card.stats), nil))
            }
            .buttonStyle(.cardLink)
            let rest = Array(group.kinds.dropFirst())
            if !rest.isEmpty {
                DSLaneGroup(title: C.groupTitle) {
                    ForEach(rest, id: \.self) { kind in metricLane(kind) }
                }
            }
        }
    }

    @ViewBuilder
    private func predictions(_ group: MetricGroup) -> some View {
        let featured = group.kinds.contains(C.featuredPrediction) ? C.featuredPrediction : group.kinds.first
        if let featured, let card = model.cardData[featured] {
            NavigationLink(value: EvolutionRoute.metric(featured)) {
                featuredBlock(kind: featured, card: card, sentence: T.predictionSentence(kind: featured, card: card, records: model.records))
            }
            .buttonStyle(.cardLink)
        }
        DSLaneGroup(title: C.predictionsTitle) {
            ForEach(group.kinds, id: \.self) { kind in
                if let card = model.cardData[kind] {
                    NavigationLink(value: EvolutionRoute.metric(kind)) {
                        DSLane(title: EvolutionSummaryConstants.predictionLabels[kind] ?? "", value: T.predictionValue(card), showsChevron: true)
                    }
                    .buttonStyle(.cardLink)
                }
            }
        }
        RecordLanes(records: model.records, now: .now)
    }

    private func featuredBlock(kind: MetricKind, card: MetricCardData, sentence: (primary: String, secondary: String?)) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(EvolutionText.value(card.stats.current, EvolutionConstants.metricFormats[kind]))
                .font(BrandFonts.number(C.featuredSize))
                .foregroundStyle(BrandColors.text)
                .lineLimit(1)
                .minimumScaleFactor(C.featuredScale)
            DSAnswerHeadline(primary: sentence.primary, secondary: sentence.secondary, level: .subpage)
            if kind == .monthlyVolume, !card.monthly.isEmpty {
                MonthlyBars(monthly: card.monthly).frame(height: EvolutionConstants.featuredChartHeight)
            } else if !card.chart.isEmpty {
                MetricChart(data: card.chart, style: .featured, goal: kind == .thresholdPace ? app.trainer.plan.flatMap { TrainerZoneTrends.goalThreshold($0.target) } : nil)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func metricLane(_ kind: MetricKind) -> some View {
        if let card = model.cardData[kind] {
            let change = EvolutionSummaryText.shortChange(kind: kind, stats: card.stats)
            NavigationLink(value: EvolutionRoute.metric(kind)) {
                DSLane(title: EvolutionConstants.metricNames[kind] ?? "", showsChevron: true) {
                    HStack(alignment: .center, spacing: DSSpacing.s2) {
                        Sparkline(points: card.chart.average, reversed: EvolutionConstants.reversedAxis.contains(kind), color: BrandColors.dim)
                            .frame(width: C.sparklineWidth, height: C.sparklineHeight)
                        DSLaneValue(text: EvolutionText.value(card.stats.current, EvolutionConstants.metricFormats[kind]))
                        if let change, let trend = change.trend.shown {
                            DSDelta(text: change.text, trend: trend)
                        }
                    }
                }
            }
            .buttonStyle(.cardLink)
        }
    }
}
