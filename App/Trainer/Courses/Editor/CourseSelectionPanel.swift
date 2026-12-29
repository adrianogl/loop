import SwiftUI

struct CourseSelectionPanel: View {
    let model: CourseEditorModel

    private typealias T = CourseEditorText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            if let point = model.selectedPoint {
                title(T.pointTitle(meters: model.selectedKilometer ?? 0, isStart: model.isStart(point)), note: T.moveNote)
                actions { Button(T.removePoint) { model.removeSelectedPoint() } }
            } else if let isFreehand = model.selectedIsFreehand {
                title(T.legTitle(meters: model.selectedKilometer ?? 0, isClosing: isClosing), note: model.selectedLegMeters.map(T.legLength))
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    DSSegmentBar(options: T.legOptions, selection: Binding(get: { isFreehand }, set: { model.setSelectionFreehand($0) }), neutral: true)
                    if model.selectedLegFailed {
                        DSStatusLine(tone: .attention, text: T.routeFailed, actionTitle: CourseText.retry, action: { model.setSelectionFreehand(isFreehand) })
                    } else {
                        note(isFreehand ? T.straightNote : T.streetsNote)
                    }
                }
                actions { Button(T.addPoint) { model.splitSelection() }.disabled(!model.canSplitSelection) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var isClosing: Bool {
        if case .closing = model.selection { return true }
        return false
    }

    private func title(_ text: String, note detail: String?) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.tight) {
            Text(text).font(.title3.weight(.bold)).foregroundStyle(BrandColors.text).monospacedDigit().accessibilityAddTraits(.isHeader)
            if let detail { note(detail) }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
    }

    private func actions(@ViewBuilder _ first: () -> some View) -> some View {
        VStack(spacing: DSSpacing.s2) {
            first().buttonStyle(.ds(.secondary))
            Button(T.done) { model.deselect() }.buttonStyle(.ds(.primary))
        }
    }
}
