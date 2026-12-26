import SwiftUI

struct WrittenTextView: View {
    let title: String
    let texts: [WrittenText]
    var showsMark = true

    var body: some View {
        if !texts.isEmpty {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                DSSectionTitle(title)
                ForEach(Array(texts.enumerated()), id: \.offset) { _, item in
                    Text(item.text.unbrokenPace).font(.callout).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
                }
                if showsMark { WrittenMarkLabel(sources: texts.map(\.source)) }
            }
            .frame(maxWidth: WrittenViewConstants.textMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
