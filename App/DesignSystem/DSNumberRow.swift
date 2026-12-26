import SwiftUI

struct DSNumberRow: View {
    let items: [DSStatItem]
    var hasTopRule = true
    var fillsWidth = true
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s3))
            : AnyLayout(HStackLayout(alignment: .top, spacing: DSSpacing.s3))
        layout {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if fillsWidth {
                    if index > 0, !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    DSStatNumber(item: item, trailing: index > 0 && index == items.count - 1 && !typeSize.isAccessibilitySize)
                } else {
                    DSStatNumber(item: item).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dsRuled(top: hasTopRule)
    }
}

struct DSStatNumber: View {
    let item: DSStatItem
    var trailing = false

    var body: some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 0) {
            Text(item.value)
                .font(BrandFonts.number(DSStatConstants.largeSize))
                .foregroundStyle(BrandColors.text)
                .lineLimit(1)
                .minimumScaleFactor(DSStatConstants.minimumScale)
            Text(item.caption).font(.footnote).foregroundStyle(BrandColors.dim)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.caption): \(item.value)")
    }
}

extension View {
    func dsRuled(top: Bool = true) -> some View {
        padding(.vertical, DSSpacing.s3)
            .overlay(alignment: .top) { if top { Rectangle().fill(BrandColors.line).frame(height: 1) } }
            .overlay(alignment: .bottom) { Rectangle().fill(BrandColors.line).frame(height: 1) }
    }
}
