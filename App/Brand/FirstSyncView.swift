import SwiftUI

struct FirstSyncView: View {
    private typealias C = FirstSyncConstants

    var body: some View {
        VStack(alignment: .leading, spacing: C.spacing) {
            Text(C.status).font(.caption).foregroundStyle(BrandColors.dim)
            DSAnswerHeadline(primary: C.title, secondary: C.detail)
            TrackStateMark(state: .spinning)
                .frame(maxWidth: .infinity)
                .padding(.vertical, C.markPadding)
            Text(C.duration).font(.footnote).foregroundStyle(BrandColors.dim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, C.contentPadding)
        .accessibilityElement(children: .combine)
    }
}
