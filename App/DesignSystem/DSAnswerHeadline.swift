import SwiftUI

struct DSAnswerHeadline: View {
    let primary: String
    var secondary: String?
    var size = DSAnswerHeadlineConstants.size

    var body: some View {
        (Text(primary).foregroundStyle(BrandColors.text) + Text(secondaryText).foregroundStyle(BrandColors.dim))
            .font(BrandFonts.display(size))
            .lineSpacing(DSAnswerHeadlineConstants.lineSpacing)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    private var secondaryText: String {
        guard let secondary, !secondary.isEmpty else { return "" }
        return DSAnswerHeadlineConstants.separator + secondary
    }
}
