import SwiftUI

struct GeminiSpendingView: View {
    let spending: GeminiSpending
    @ScaledMetric(relativeTo: .largeTitle) private var amountSize = C.amountSize

    private typealias C = GeminiSpendingConstants
    private typealias T = GeminiSpendingText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s6) {
            gauge(
                C.title, amount: spending.month.micros, caption: String(format: C.limitFormat, T.money(GeminiConstants.monthlyMicros), spending.monthName),
                share: T.share(spending.month), spoken: C.spokenShareFormat, warning: spending.monthLimit ? C.monthLimit : nil,
                detail: String(format: C.monthLimitDetailFormat, spending.nextMonthName)
            )
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                DSSectionTitle(C.usesTitle)
                ForEach(GeminiUse.allCases, id: \.self, content: use)
            }
            if let balance = spending.balance {
                gauge(
                    C.creditTitle, amount: T.remaining(balance), caption: T.creditCaption(balance),
                    share: balance.purchased > 0 ? Double(T.remaining(balance)) / Double(balance.purchased) : 0,
                    spoken: C.spokenCreditFormat, warning: T.creditWarning(T.status(balance)), detail: C.creditDetail
                )
            }
            value(C.texts, String(format: C.textsLimitFormat, spending.month.texts, GeminiConstants.monthlyTexts))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, DSSpacing.s4)
    }

    private func use(_ use: GeminiUse) -> some View {
        let isLimited = use == .conversation && spending.conversationLimit && !spending.monthLimit
        return VStack(alignment: .leading, spacing: C.useSpacing) {
            value(C.useTitles[use] ?? "", T.money(spending.month[use].micros))
            bar(T.share(use, spending.month), isWarning: isLimited, spoken: C.spokenUseFormat)
            Text(T.caption(use, spending.month)).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            if isLimited { warning(C.conversationLimit, String(format: C.conversationLimitDetailFormat, spending.nextMonthName)) }
        }
    }

    private func gauge(_ title: String, amount: Int, caption: String, share: Double, spoken: String, warning text: String?, detail: String) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            VStack(alignment: .leading, spacing: 0) {
                DSSectionTitle(title)
                Text(T.money(amount))
                    .font(.system(size: amountSize, weight: .bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(C.amountMinimumScale)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(BrandColors.text)
                Text(caption).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
            bar(share, isWarning: text != nil, spoken: spoken)
            if let text { warning(text, detail) }
        }
    }

    private func bar(_ share: Double, isWarning: Bool, spoken: String) -> some View {
        DSProgressBar(value: share, color: isWarning ? BrandColors.attention : BrandColors.accentFill, height: C.barHeight)
            .accessibilityHidden(false)
            .accessibilityElement()
            .accessibilityLabel(String(format: spoken, Int((share * 100).rounded())))
    }

    private func warning(_ title: String, _ detail: String) -> some View {
        Text("\(Text(title).fontWeight(.semibold).foregroundStyle(BrandColors.attentionText)) \(detail)")
            .font(.callout)
            .foregroundStyle(BrandColors.text)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func value(_ title: String, _ value: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DSSpacing.s3) {
                Text(title)
                Spacer(minLength: 0)
                Text(value).fontWeight(.semibold).monospacedDigit()
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                Text(value).fontWeight(.semibold).monospacedDigit()
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.callout)
        .foregroundStyle(BrandColors.text)
        .accessibilityElement(children: .combine)
    }
}
