import Insights
import LoopCore
import SwiftUI

struct TrainerDonePickerView: View {
    @Environment(AppModel.self) private var app
    let day: Day
    @State private var draft: TrainerReorderDraft?
    @State private var choice: TrainerDoneChoice?
    @State private var start: TrainerReorderStart?

    private typealias T = TrainerDoneSwapText

    var body: some View {
        DSModalStack {
            ScrollView {
                if let draft {
                    TrainerDonePickerList(draft: draft, choice: $choice)
                        .padding(.horizontal, BrandConstants.screenPadding)
                        .padding(.vertical, DSSpacing.s2)
                }
            }
            .background(BrandBackground())
            .navigationTitle(T.pickerTitle)
            .navigationBarTitleDisplayMode(.inline)
            .dsModalCancel(TrainerReorderText.back)
            .safeAreaInset(edge: .bottom) {
                Button(T.see) { start = choice.map { .done(TrainerDoneChoiceStart(day: day, choice: $0)) } }
                    .buttonStyle(.ds(.primary))
                    .disabled(choice == nil)
                    .padding(.horizontal, BrandConstants.screenPadding)
                    .padding(.vertical, DSSpacing.s2)
                    .background(BrandBackground())
            }
            .dsModal(item: $start) { TrainerReorderView(start: $0) }
        }
        .onAppear {
            guard draft == nil else { return }
            draft = app.trainer.reorderDraft(allowsNoDays: true)
            if let found = app.trainer.detectedDoneSwap?.swap, found.day == day { choice = found.choice }
        }
    }
}

struct TrainerDonePickerList: View {
    let draft: TrainerReorderDraft
    @Binding var choice: TrainerDoneChoice?

    private typealias T = TrainerDoneSwapText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSLaneGroup(first: true) {
                ForEach(TrainerEngine.doneOptions(draft)) { option in
                    lane(
                        T.optionTitle(option), detail: T.optionDetail(option, outside: draft.tray.contains(option.source) && !draft.missed.contains(option.source)),
                        value: .workout(option.source)
                    )
                }
                lane(T.none, detail: T.noneDetail, value: .extra)
            }
            Text(choice == .extra ? T.noneNote : T.pickerNote).font(.footnote).foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func lane(_ title: String, detail: String, value: TrainerDoneChoice) -> some View {
        Button { choice = value } label: {
            DSLane(title: title, detail: detail) {
                if choice == value {
                    Text(TrainerDayScreenText.doneMark).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.accent)
                }
            }
        }
        .buttonStyle(.cardLink)
        .accessibilityAddTraits(choice == value ? .isSelected : [])
    }
}
