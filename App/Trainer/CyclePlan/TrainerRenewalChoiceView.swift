import Insights
import SwiftUI

struct TrainerRenewalChoiceView: View {
    @Environment(AppModel.self) private var app
    let plan: TrainerPlan
    let record: TrainerCycleRecord

    private typealias T = TrainerRenewalChoiceText

    var body: some View {
        if let choice = TrainerEngine.currentRenewalChoice(plan) {
            VStack(alignment: .leading, spacing: 0) {
                note(T.chosen(choice, plan: plan))
                if app.trainer.canUndoRenewalChoice {
                    Button(T.undo) { Task { await app.trainer.undoRenewalChoice() } }.buttonStyle(.ds(.text))
                }
            }
            .disabled(app.trainer.isWorking)
        } else if let offer = app.trainer.renewalOffer {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                switch offer {
                case .fewerRuns(let fewer):
                    VStack(alignment: .leading, spacing: DSSpacing.s1) {
                        if let missed = record.missedRuns { note(T.needed(missed)) }
                        note(T.preview(fewer, startMeters: plan.startMeters ?? fewer.startMeters, peakMeters: plan.peakMeters ?? fewer.peakMeters))
                    }
                    Button(T.change(fewer)) { choose(.fewerRuns) }.buttonStyle(.ds(.outline))
                case .easyWeek(let offer):
                    note(T.offer(offer))
                    HStack(spacing: DSSpacing.s3) {
                        Button(T.startNow) { choose(.startNow) }.buttonStyle(.ds(.outline))
                        Button(T.easyWeek) { choose(.easyWeek) }.buttonStyle(.ds(.secondary))
                    }
                    Button(TrainerCyclesText.keep(offer.keptPeakMeters)) { choose(.keepPeak) }.buttonStyle(.ds(.text))
                }
            }
            .disabled(app.trainer.isWorking)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
    }

    private func choose(_ option: TrainerRenewalOption) {
        Task { await app.trainer.chooseRenewal(option) }
    }
}
