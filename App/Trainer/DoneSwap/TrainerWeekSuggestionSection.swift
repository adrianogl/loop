import Insights
import LoopCore
import SwiftUI

struct TrainerWeekSuggestionSection: View {
    @Environment(AppModel.self) private var app
    let onOpen: (TrainerWeekSuggestion) -> Void

    private var model: TrainerModel { app.trainer }

    var body: some View {
        if !app.isRefreshing {
            if let found = model.detectedDoneSwap {
                TrainerDoneSwapCard(swap: found.swap, initial: found.initial, today: model.currentDay) {
                    onOpen(.reorder(.done(TrainerDoneChoiceStart(day: found.swap.day, choice: found.swap.choice))))
                } onOther: {
                    onOpen(.pickDone(found.swap.day))
                } onKeep: {
                    model.keepDoneSwapDays([found.swap.day])
                }
            } else if let suggestion = model.missedSuggestion {
                TrainerMissedCard(suggestion: suggestion) {
                    if let fit = suggestion.fit { onOpen(.reorder(.missed(fit))) }
                } onKeep: {
                    model.keepMissed(suggestion)
                }
            }
        }
    }
}

struct TrainerWeekSuggestionView: View {
    let suggestion: TrainerWeekSuggestion

    var body: some View {
        switch suggestion {
        case .reorder(let start): TrainerReorderView(start: start)
        case .pickDone(let day): TrainerDonePickerView(day: day)
        }
    }
}
