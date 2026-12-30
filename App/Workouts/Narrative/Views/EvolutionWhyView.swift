import LoopCore
import SwiftUI

struct EvolutionWhyView: View {
    let model: EvolutionModel
    @Environment(AppModel.self) private var app: AppModel?
    @State private var history: SharedHistory?

    var body: some View {
        let input = input
        let source = PageSource.evolution(input, history: history)
        let text = app?.pages.evolution(source, input: input) ?? .app(source)
        VStack(spacing: 0) { EvolutionWhyContent(week: text.week, topics: text.topics) }
            .task(id: EvolutionPageKey(input: input, isOn: app?.gemini.isOn == true)) {
                guard let app, !model.isStale, !model.isLoadingPeriod else { return }
                history = await app.sharedHistory()
                guard !Task.isCancelled else { return }
                await app.pages.openEvolution(.evolution(input, history: history), input: input)
            }
    }

    private var input: EvolutionPageInput {
        EvolutionPageInput(
            week: app?.closedWeekStart ?? PageSource.closedWeek(today: model.today, published: nil), period: model.overallPeriod, indicators: model.unexplainedIndicators,
            volume: model.volume.weekly, strengthWeeks: model.strengthWeeks, zoneShift: model.zoneShift,
            today: model.today, windowStart: model.overallPeriod.windowStart(today: model.today, planStart: model.planStart), firstWeek: model.firstWeek, isOpening: model.isOpeningPeriod
        )
    }
}

struct EvolutionWhyContent: View {
    let week: Day?
    let topics: [WrittenTopic]
    @Environment(\.horizontalSizeClass) private var sizeClass

    private typealias C = EvolutionPageConstants

    var body: some View {
        if !topics.isEmpty {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                DSSectionTitle(C.title, trailing: week.map { String(format: C.weekFormat, $0.dayMonth, $0.adding(days: C.daysPerWeek - 1).dayMonth) })
                SummaryTopicsView(topics: topics, columns: sizeClass == .regular ? C.wideColumns : 1)
            }
            .dsRuled()
        }
    }
}
