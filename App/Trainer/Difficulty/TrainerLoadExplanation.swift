import SwiftUI

struct TrainerLoadExplanationText: View {
    let explanation: TrainerLoadExplanation

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            if let reason = explanation.reason { Text(reason).foregroundStyle(BrandColors.text) }
            if let note = explanation.note { Text(note).foregroundStyle(BrandColors.dim) }
        }
        .font(.subheadline)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
