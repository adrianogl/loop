import LoopCore
import SwiftUI

struct GeminiCreditForm: View {
    let credit: GeminiCredit?
    let save: (GeminiCredit?) -> Void
    @State private var isOpen = false
    @State private var amount = ""
    @State private var date = Date.now

    private typealias C = GeminiSpendingConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            if isOpen {
                GeminiTextField(label: C.creditAmount, placeholder: C.creditAmountPlaceholder, text: $amount, keyboard: .decimalPad)
                DatePicker(C.creditDay, selection: $date, in: ...Date.now, displayedComponents: .date)
                    .font(.callout)
                    .foregroundStyle(BrandColors.text)
                Button(C.creditSave) { close(entered) }
                    .buttonStyle(.ds(.primary))
                    .disabled(entered == nil)
                HStack {
                    Button(NarrativeSettingsText.cancel) { isOpen = false }.buttonStyle(.ds(.text))
                    Spacer(minLength: DSSpacing.s2)
                    if credit != nil {
                        Button(C.creditRemove) { close(nil) }.buttonStyle(.ds(.destructive))
                    }
                }
            } else {
                Button(credit == nil ? C.creditAdd : C.creditEdit, action: open).buttonStyle(.ds(.text))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var entered: GeminiCredit? { GeminiSpendingText.credit(amount, day: Day.today(now: date)) }

    private func open() {
        if let credit {
            amount = TodayText.decimal(Double(credit.micros) / GeminiConstants.microsPerDollar, fractionDigits: 2)
            date = Day(iso: credit.day)?.chartDate ?? .now
        }
        isOpen = true
    }

    private func close(_ credit: GeminiCredit?) {
        save(credit)
        isOpen = false
        amount = ""
    }
}
