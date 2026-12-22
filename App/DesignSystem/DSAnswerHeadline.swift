import SwiftUI

struct DSAnswerHeadline: View {
    let primary: String
    var secondary: String?
    var level: DSAnswerLevel = .page
    var breaksLine = false

    var body: some View {
        (Text(primary).foregroundStyle(BrandColors.text) + Text(secondaryText).foregroundStyle(BrandColors.dim))
            .font(BrandFonts.display(level.size))
            .lineSpacing(DSAnswerHeadlineConstants.lineSpacing)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    private var secondaryText: String {
        guard let secondary, !secondary.isEmpty else { return "" }
        return (breaksLine ? DSAnswerHeadlineConstants.lineBreak : DSAnswerHeadlineConstants.separator) + secondary
    }
}
