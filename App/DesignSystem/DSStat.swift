import SwiftUI

enum DSStatSize {
    case regular, large

    var fontSize: CGFloat {
        switch self {
        case .regular: DSStatConstants.regularSize
        case .large: DSStatConstants.largeSize
        }
    }
}

struct DSStat: View {
    let value: String?
    let label: String
    var color: Color = BrandColors.text
    var size: DSStatSize = .regular
    var boxed = false

    var body: some View {
        if let value {
            content(value)
        }
    }

    private func content(_ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(BrandFonts.number(size.fontSize))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(DSStatConstants.minimumScale)
            Text(label)
                .font(.caption2)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(boxed ? DSSpacing.s3 : 0)
        .background {
            if boxed { RoundedRectangle(cornerRadius: DSRadius.medium, style: .continuous).fill(BrandColors.track) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
    }
}

enum DSTrend {
    case better, worse, same
}

struct DSDelta: View {
    let text: String
    let trend: DSTrend?
    var font: Font = .caption.weight(.semibold)

    var body: some View {
        HStack(spacing: DSStatConstants.deltaIconSpacing) {
            if let trend {
                Image(systemName: Self.symbol(trend))
                    .font(font)
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
            Text(text)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .font(font)
        .foregroundStyle(trend.map(Self.textColor) ?? BrandColors.dim)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(trend.map { "\(Self.word($0)): \(text)" } ?? text)
    }

    static func color(_ trend: DSTrend) -> Color {
        switch trend {
        case .better: BrandColors.accent
        case .worse: BrandColors.attention
        case .same: BrandColors.neutralText
        }
    }

    static func textColor(_ trend: DSTrend) -> Color {
        switch trend {
        case .worse: BrandColors.attentionText
        default: color(trend)
        }
    }

    static func symbol(_ trend: DSTrend) -> String {
        switch trend {
        case .better: DSStatConstants.betterSymbol
        case .worse: DSStatConstants.worseSymbol
        case .same: DSStatConstants.sameSymbol
        }
    }

    static func word(_ trend: DSTrend) -> String {
        switch trend {
        case .better: DSStatConstants.betterWord
        case .worse: DSStatConstants.worseWord
        case .same: DSStatConstants.sameWord
        }
    }
}

struct DSTrendPill: View {
    let trend: DSTrend

    var body: some View {
        HStack(spacing: DSStatConstants.deltaIconSpacing) {
            Image(systemName: DSDelta.symbol(trend)).imageScale(.small).accessibilityHidden(true)
            Text(DSDelta.word(trend))
        }
        .font(.caption.weight(.bold))
        .foregroundStyle(DSDelta.textColor(trend))
        .padding(.horizontal, DSStatConstants.pillHorizontalPadding)
        .padding(.vertical, DSStatConstants.pillVerticalPadding)
        .background(DSDelta.color(trend).opacity(DSStatConstants.pillFillOpacity), in: Capsule())
        .fixedSize()
    }
}
