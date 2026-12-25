import SwiftUI

struct InstallExpiryView: View {
    private typealias C = NoticeInboxViewConstants

    @Environment(\.dismiss) private var dismiss
    let model: InstallExpiryModel
    @State var connection: InstallConnection?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                header
                if let expiry = model.expiry, let daysLeft = model.daysLeft {
                    DSAnswerHeadline(
                        primary: InstallExpiryText.headline(daysLeft: daysLeft),
                        secondary: InstallExpiryText.headlineDate(expiry: expiry, calendar: model.calendar), breaksLine: true
                    )
                }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(InstallExpiryText.steps(source: model.source, connection: connection, device: model.device)) { row($0) }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .presentationDragIndicator(.visible)
        .task {
            for await update in InstallConnectionMonitor.updates() { connection = update }
        }
    }

    private var header: some View {
        ZStack {
            Text(InstallExpiryText.pageTitle)
                .font(.headline)
                .foregroundStyle(BrandColors.text)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: C.closeSymbol).font(.subheadline.weight(.bold))
                        .foregroundStyle(BrandColors.text)
                        .frame(width: C.bellTapSize, height: C.bellTapSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(NoticeInboxText.close)
                Spacer(minLength: 0)
            }
        }
        .padding(.top, DSSpacing.s3)
    }

    private func row(_ step: InstallExpiryStep) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: C.rowSpacing) {
            Text(step.mark.symbol)
                .font(.body.weight(.bold))
                .foregroundStyle(step.mark.color)
                .frame(width: InstallExpiryConstants.markWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(step.title).font(.body.weight(.semibold)).foregroundStyle(BrandColors.text)
                Text(step.detail).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, C.rowVerticalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}
