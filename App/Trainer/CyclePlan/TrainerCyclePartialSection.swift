import Insights
import LoopCore
import SwiftUI

struct TrainerCyclePartialSection: View {
    let partial: TrainerCyclePartial

    private typealias T = TrainerCyclePartialText

    var body: some View {
        let tone = T.tone(partial)
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                Text(T.title).font(.headline).foregroundStyle(BrandColors.text).accessibilityAddTraits(.isHeader)
                Text(tone.marked(T.headline(partial))).font(.subheadline.weight(.semibold)).foregroundStyle(tone.color)
                Text(T.summary(partial)).font(.subheadline).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
            DSLaneGroup {
                ForEach(T.lanes(partial)) { TrainerPartialLaneView(lane: $0) }
                if let suggestion = partial.suggestion { TrainerPartialLaneView(lane: T.suggestionLane(suggestion)) }
            }
            if let suggestion = partial.suggestion {
                TrainerCycleDecisionButtons(week: partial.week, suggestion: suggestion, accept: T.accept(suggestion), keep: T.keep(suggestion))
            }
            if let footer = T.footer(partial) {
                Text(footer).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}

struct TrainerPartialLaneView: View {
    let lane: TrainerPartialLane

    var body: some View {
        DSLane(title: lane.title) {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                DSLaneValue(text: lane.value, style: lane.isPlainText ? .text : .number)
                if let note = lane.note { Text(note).font(.caption.weight(.semibold)).foregroundStyle(lane.tone.color) }
            }
        }
    }
}

struct TrainerCycleDecisionButtons: View {
    @Environment(AppModel.self) private var app
    let week: Day
    let suggestion: TrainerCycleSuggestion
    let accept: String
    let keep: String

    var body: some View {
        HStack(spacing: DSSpacing.s3) {
            Button(accept) { decide(true) }.buttonStyle(.ds(.outline))
            Button(keep) { decide(false) }.buttonStyle(.ds(.secondary))
        }
        .disabled(app.trainer.isWorking)
    }

    private func decide(_ accepted: Bool) {
        Task { await app.trainer.decide(week: week, suggestion: suggestion, accepted: accepted) }
    }
}
