import LoopCore
import RemoteSync
import SwiftUI

struct NarrativeSpendingSection: View {
    @State private var model: NarrativeSpendingModel

    init(account: AccountModel) {
        _model = State(initialValue: NarrativeSpendingModel(client: { account.adminClient() }))
    }

    var body: some View {
        NarrativeSpendingContent(state: model.state) { Task { await model.load() } }
            .task { await model.load() }
    }
}

struct NarrativeSpendingContent: View {
    let state: NarrativeSpendingState
    var today = Day.today()
    let retry: () -> Void

    private typealias C = NarrativeSpendingConstants
    private typealias T = NarrativeSpendingText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            switch state {
            case .loading:
                DSSectionTitle(C.title)
                ProgressView()
            case .failed:
                DSSectionTitle(C.title)
                failure
            case .loaded(let spending):
                month(spending)
                if !spending.history.isEmpty { history(spending) }
                Text(C.footer).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, DSSpacing.s4)
    }

    private var failure: some View {
        HStack(spacing: DSSpacing.s2) {
            Text(C.failed).font(.subheadline).foregroundStyle(BrandColors.dim)
            Spacer(minLength: DSSpacing.s2)
            Button(C.retry, action: retry)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.accent)
                .frame(minHeight: DSLaneConstants.minHeight)
        }
    }

    private func month(_ spending: NarrativeSpending) -> some View {
        let isReached = T.isLimitReached(spending)
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            gauge(
                C.title, amount: spending.spentUsd, caption: T.limit(spending), share: T.share(spending), spoken: C.spokenShareFormat,
                warning: isReached ? C.limitReached : nil, detail: T.limitDetail(spending)
            )
            if let credit = spending.credit {
                let status = T.creditStatus(credit, limitUsd: spending.limitUsd, today: today)
                gauge(
                    C.creditTitle, amount: T.creditUsd(credit, status: status), caption: T.creditCaption(credit, status: status),
                    share: T.creditShare(credit, status: status), spoken: C.spokenCreditFormat, warning: T.creditWarning(status), detail: C.creditDetail
                )
                .padding(.top, DSSpacing.s4)
            }
            VStack(spacing: 0) {
                row(C.texts, String(format: C.textsFormat, spending.texts, spending.textLimit))
                if spending.texts > 0 {
                    line
                    row(C.average, T.money(spending.averageUsd))
                }
            }
        }
    }

    private func gauge(
        _ title: String, amount: Double, caption: String, share: Double, spoken: String, warning: String?, detail: String
    ) -> some View {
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
                Text(caption).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
            DSProgressBar(value: share, color: warning == nil ? BrandColors.accentFill : BrandColors.attention, height: C.barHeight)
                .accessibilityHidden(false)
                .accessibilityElement()
                .accessibilityLabel(String(format: spoken, Int((share * 100).rounded())))
            if let warning {
                Text("\(Text(warning).fontWeight(.semibold).foregroundStyle(BrandColors.attentionText)) \(detail)")
                    .font(.callout)
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func history(_ spending: NarrativeSpending) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            DSSectionTitle(C.history)
            ForEach(spending.history, id: \.month) { item in
                if item != spending.history.first { line }
                row(T.history(item, current: spending.month), T.money(item.spentUsd))
            }
        }
    }

    @ScaledMetric(relativeTo: .largeTitle) private var amountSize = C.amountSize

    private var line: some View {
        Rectangle().fill(BrandColors.line).frame(height: 1)
    }

    private func row(_ title: String, _ value: String) -> some View {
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
        .padding(.vertical, DSSpacing.s3)
        .accessibilityElement(children: .combine)
    }
}
