import SwiftUI

struct DSLane<Trailing: View>: View {
    let title: String
    var detail: String?
    var dimmed = false
    var isLink = false
    var showsChevron = false
    var tint: Color?
    @ViewBuilder var trailing: Trailing

    private typealias C = DSLaneConstants

    private var titleColor: Color {
        if let tint { return tint }
        if isLink { return BrandColors.accent }
        return dimmed ? BrandColors.dim : BrandColors.text
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: C.spacing) {
            VStack(alignment: .leading, spacing: C.detailSpacing) {
                Text(title)
                    .font(isLink || tint != nil ? .subheadline.weight(.semibold) : .subheadline)
                    .foregroundStyle(titleColor)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail, !detail.isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(BrandColors.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: C.spacing)
            trailing
            if showsChevron {
                Image(systemName: C.chevron)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandColors.dim)
            }
        }
        .padding(.vertical, C.verticalPadding)
        .padding(.horizontal, C.horizontalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

extension DSLane where Trailing == DSLaneValue {
    init(title: String, detail: String? = nil, value: String, color: Color = BrandColors.text, style: DSLaneValueStyle = .number, dimmed: Bool = false, showsChevron: Bool = false) {
        self.init(title: title, detail: detail, dimmed: dimmed, showsChevron: showsChevron) {
            DSLaneValue(text: value, color: color, style: style)
        }
    }
}

extension DSLane where Trailing == EmptyView {
    init(title: String, detail: String? = nil, dimmed: Bool = false, showsChevron: Bool = false) {
        self.init(title: title, detail: detail, dimmed: dimmed, showsChevron: showsChevron) { EmptyView() }
    }
}

struct DSLaneValue: View {
    let text: String
    var color: Color = BrandColors.text
    var style: DSLaneValueStyle = .number

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .multilineTextAlignment(.trailing)
            .lineLimit(2)
    }

    private var font: Font {
        switch style {
        case .number: BrandFonts.number(DSLaneConstants.valueSize)
        case .text: .subheadline
        case .strong: .subheadline.weight(.semibold)
        }
    }
}

struct DSLaneGroup<Content: View>: View {
    var title: String?
    var first = false
    var hidesBottomLine = false
    @ViewBuilder var content: Content

    private typealias C = DSLaneConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                DSSectionTitle(title)
                    .padding(.top, first ? 0 : C.groupTop)
                    .padding(.bottom, C.groupLabelBottom)
            }
            VStack(alignment: .leading, spacing: 0) { content }
                .overlay(alignment: .bottom) {
                    if !hidesBottomLine { Rectangle().fill(BrandColors.line).frame(height: 1) }
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct DSLaneLink: View {
    let title: String
    var trailing: String?

    var body: some View {
        DSLane(title: title, isLink: true, showsChevron: true) {
            if let trailing {
                Text(trailing).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
    }
}
