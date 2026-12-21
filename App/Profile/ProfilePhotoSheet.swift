import SwiftUI

struct ProfilePhotoSheet: View {
    let choices: [ProfilePhotoChoice]
    let choose: (ProfilePhotoChoice) -> Void

    private typealias C = ProfileConstants

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(choices.enumerated()), id: \.element) { index, choice in
                Button { choose(choice) } label: {
                    Text(choice.title)
                        .font(.body)
                        .foregroundStyle(choice == .remove ? BrandColors.danger : BrandColors.text)
                        .frame(maxWidth: .infinity, minHeight: C.sheetRowHeight, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .top) {
                    if index > 0 { Rectangle().fill(BrandColors.line).frame(height: 1) }
                }
            }
        }
        .padding(.horizontal, BrandConstants.screenPadding)
        .padding(.top, C.sheetTop)
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(C.sheetTop + C.sheetBottom + CGFloat(choices.count) * C.sheetRowHeight)])
        .presentationDragIndicator(.visible)
    }
}
