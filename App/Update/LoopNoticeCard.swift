import SwiftUI

struct LoopNoticeCard: View {
    let url: URL
    let dismiss: () -> Void

    private typealias C = LoopNoticeConstants
    private typealias T = LoopNoticeText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(T.label)
            Text(T.title)
                .font(.title3.weight(.heavy))
                .foregroundStyle(BrandColors.text)
            Text(T.text)
                .font(.subheadline)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                ForEach(Array(T.steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
                        Text("\(index + 1)")
                            .font(.system(size: C.stepNumberSize, weight: .bold))
                            .foregroundStyle(BrandColors.accent)
                            .frame(width: C.stepBadgeSize, height: C.stepBadgeSize)
                            .background(BrandColors.iconTile, in: Circle())
                        Text(step)
                            .font(.subheadline)
                            .foregroundStyle(BrandColors.neutralText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.top, DSSpacing.s1)
            Link(T.download, destination: url)
                .buttonStyle(.ds(.primary))
                .padding(.top, DSSpacing.s2)
            Button(action: dismiss) {
                Text(T.dismiss)
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.dim)
                    .frame(maxWidth: .infinity, minHeight: DSButtonConstants.textHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .brandCard()
    }
}
