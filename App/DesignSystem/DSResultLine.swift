import SwiftUI

struct DSResultLine: View {
    let tone: DSResultTone
    let text: String

    var body: some View {
        Text(tone.mark + DSResultLineConstants.separator + text)
            .font(.footnote)
            .foregroundStyle(tone.color)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(tone.spokenName + ", " + text)
    }
}
