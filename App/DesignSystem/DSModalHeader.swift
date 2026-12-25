import SwiftUI

struct DSModalHeader<Trailing: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        ZStack {
            Text(title)
                .font(.headline)
                .foregroundStyle(BrandColors.text)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button(DSModalHeaderConstants.close) { dismiss() }.buttonStyle(.ds(.text)).fixedSize()
                Spacer(minLength: DSSpacing.s2)
                trailing
            }
        }
    }
}

extension DSModalHeader where Trailing == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}
