import SwiftUI

struct TrainerPlanCardHeader: View {
    let label: String
    let info: String?
    let title: String
    let support: String?

    var body: some View {
        VStack(alignment: .leading, spacing: TrainerPlanScreenConstants.cardSpacing) {
            HStack(alignment: .firstTextBaseline) {
                DSCardLabel(label)
                Spacer(minLength: 6)
                if let info {
                    Text(info).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
            Text(title).font(.title3.weight(.bold)).foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
            if let support {
                Text(support).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        }
    }
}

struct TrainerPlanRow<Trailing: View>: View {
    let title: String
    var showsChevron = false
    var showsDivider = true
    var brand: BrandService?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(spacing: 0) {
            if showsDivider { Rectangle().fill(BrandColors.line).frame(height: 1) }
            HStack(spacing: 10) {
                if let brand { BrandLogoView(service: brand, size: TrainerPlanScreenConstants.rowLogoSize) }
                Text(title).font(.subheadline).foregroundStyle(BrandColors.text)
                Spacer(minLength: 8)
                trailing
                if showsChevron { CardLinkChevron() }
            }
            .frame(minHeight: TrainerPlanScreenConstants.rowMinHeight)
        }
        .contentShape(Rectangle())
    }
}

struct TrainerPlanRowValue: View {
    let text: String?

    var body: some View {
        if let text {
            Text(text).font(.subheadline).foregroundStyle(BrandColors.dim).multilineTextAlignment(.trailing)
        }
    }
}

extension TrainerPlanRow where Trailing == TrainerPlanRowValue {
    init(title: String, value: String?, showsChevron: Bool = false, showsDivider: Bool = true, brand: BrandService? = nil) {
        self.init(title: title, showsChevron: showsChevron, showsDivider: showsDivider, brand: brand) {
            TrainerPlanRowValue(text: value)
        }
    }
}

struct TrainerPlanPageFrame<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) { content }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
        }
        .background(BrandBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct TrainerPlanSheetFrame<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        NavigationStack {
            TrainerPlanPageFrame(title: title) { content }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button(TrainerPlanScreenText.close) { dismiss() } }
                }
        }
    }
}
