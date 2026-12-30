import Insights
import SwiftUI

struct SameEffortDetailView: View {
    let topic: SameEffortTopic
    @State private var model: SameEffortDetailModel

    private typealias C = SameEffortViewConstants
    private typealias T = SameEffortText

    init(topic: SameEffortTopic, model: SameEffortDetailModel) {
        self.topic = topic
        _model = State(initialValue: model)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                header
                MetricPeriodBar(period: model.period, planStart: model.planStart) { period in Task { await model.select(period: period) } }
                if model.report == nil {
                    BrandLoader(size: .regular).frame(maxWidth: .infinity).padding(.top, MetricDetailConstants.loaderTop)
                } else {
                    content.opacity(model.isLoading ? MetricDetailConstants.loadingOpacity : 1)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load() }
    }

    private var title: String {
        switch topic {
        case .pace(let kind): C.pageTitles[kind] ?? ""
        case .endurance: C.fadeTitle
        }
    }

    private var progress: SameEffortProgress? {
        guard case .pace(let kind) = topic else { return nil }
        return model.report?[kind]
    }

    private var endurance: LongRunEndurance? { topic == .endurance ? model.report?.endurance : nil }

    @ViewBuilder
    private var header: some View {
        if let progress {
            let sentence = T.detailSentence(progress)
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                SameEffortPaces(progress: progress, beforeSize: C.detailBeforeSize, nowSize: MetricDetailConstants.numberSize)
                DSAnswerHeadline(primary: sentence.primary, secondary: sentence.secondary, level: .subpage)
            }
        } else if let endurance {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                LongRunFigure(endurance: endurance, size: MetricDetailConstants.numberSize)
                DSAnswerHeadline(
                    primary: endurance.holds.map { T.capitalized($0 ? C.holds : C.fades) + "." } ?? T.fadeSummary(endurance),
                    secondary: endurance.typical == nil ? nil : T.fadeLimit(endurance), level: .subpage
                )
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let progress {
            if progress.isMeasured { chart(SameEffortChartBuilder.make(progress), caption: C.fasterUp, legend: String(format: C.legendFormat, progress.groupSize)) }
            section(String(format: C.tableTitleFormat[progress.kind] ?? "", progress.recentRuns.count)) { ScoreTableView(table: T.table(progress)) }
            section(C.decisionTitle) { paragraph(T.decision(progress)) }
            if let source = C.sources[progress.kind] { sourceLink(source) }
        } else if let endurance {
            chart(SameEffortChartBuilder.make(endurance), caption: C.fadeUp, legend: C.fadeLegend)
            section(String(format: C.fadeTableTitleFormat, endurance.recentRuns.count)) { ScoreTableView(table: T.fadeTable(endurance)) }
            section(C.decisionTitle) { paragraph(T.fadeDecision(endurance)) }
            sourceLink(.durability)
        } else {
            paragraph(C.empty)
        }
    }

    private func chart(_ data: SameEffortChartData, caption: String, legend: String) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(caption).font(.caption).foregroundStyle(BrandColors.dim)
            SameEffortChart(data: data, style: .full)
            Text(legend).font(.caption).foregroundStyle(BrandColors.dim)
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(title)
            content()
        }
        .padding(.top, DSSpacing.s2)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
    }

    private func sourceLink(_ kind: MetricKind) -> some View {
        NavigationLink(value: EvolutionRoute.metric(kind)) {
            DSLane(title: EvolutionConstants.metricNames[kind] ?? "", detail: C.sourceNote, showsChevron: true)
        }
        .buttonStyle(.cardLink)
    }
}
