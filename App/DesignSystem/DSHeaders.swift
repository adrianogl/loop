import SwiftUI

struct DSSectionTitle: View {
    let text: String
    var trailing: String?

    init(_ text: String, trailing: String? = nil) {
        self.text = text
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            Text(text)
                .font(.headline)
                .foregroundStyle(BrandColors.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if let trailing {
                Text(trailing).font(.footnote).foregroundStyle(BrandColors.dim).multilineTextAlignment(.trailing)
            }
        }
    }
}
