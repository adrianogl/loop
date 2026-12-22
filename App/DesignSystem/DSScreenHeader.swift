import SwiftUI

struct DSScreenHeader<Status: View, Trailing: View>: View {
    let title: String
    var subtitle: String?
    var showsTitleWhenCompact = false
    @ViewBuilder var status: Status
    @ViewBuilder var trailing: Trailing

    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Group {
            if sizeClass == .regular || showsTitleWhenCompact {
                titled
            } else {
                compact
            }
        }
        .padding(.bottom, DSScreenHeaderConstants.bottomSpacing)
    }

    private var compact: some View {
        HStack(alignment: .center, spacing: DSSpacing.s2) {
            VStack(alignment: .leading, spacing: DSScreenHeaderConstants.statusSpacing) {
                status
            }
            Spacer(minLength: DSSpacing.s2)
            trailing
        }
    }

    private var titled: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            VStack(alignment: .leading, spacing: DSScreenHeaderConstants.statusSpacing) {
                status
            }
            VStack(alignment: .leading, spacing: 2) {
                if let subtitle {
                    Text(subtitle).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                HStack(alignment: .firstTextBaseline) {
                    ViewThatFits(in: .horizontal) {
                        Text(title).font(BrandFonts.largeTitle).lineLimit(1)
                        Text(title).font(BrandFonts.display(DSScreenHeaderConstants.narrowTitleSize))
                    }
                    .foregroundStyle(BrandColors.text)
                    .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: DSSpacing.s2)
                    trailing
                }
            }
        }
    }
}

extension DSScreenHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, @ViewBuilder status: () -> Status) {
        self.init(title: title, subtitle: subtitle, status: status, trailing: { EmptyView() })
    }
}

extension DSScreenHeader where Status == EmptyView, Trailing == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle, status: { EmptyView() }, trailing: { EmptyView() })
    }
}
