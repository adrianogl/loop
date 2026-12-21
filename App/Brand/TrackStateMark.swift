import SwiftUI

private typealias M = TrackStateMarkConstants

struct TrackStateMark: View {
    let state: TrackStateMarkState
    var width = M.width
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            switch state {
            case .spinning:
                DSTrackOvalShape(inset: M.line / 2).stroke(BrandColors.track, lineWidth: M.line)
                TimelineView(.animation(paused: reduceMotion)) { context in
                    let phase = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: M.lapSeconds) / M.lapSeconds
                    arc(from: phase)
                }
            case .done:
                DSTrackOvalShape(inset: M.line / 2).stroke(BrandColors.accentFill, lineWidth: M.line)
                symbol(M.doneSymbol, color: BrandColors.accent)
            case .pending:
                DSTrackOvalShape(inset: M.dashedLine / 2)
                    .stroke(BrandColors.attention, style: StrokeStyle(lineWidth: M.dashedLine, dash: M.dash))
                symbol(M.pendingSymbol, color: BrandColors.attentionText)
            }
        }
        .frame(width: width, height: width * M.heightRatio)
        .accessibilityHidden(true)
    }

    private func arc(from start: Double) -> some View {
        let end = start + M.arc
        let style = StrokeStyle(lineWidth: M.line, lineCap: .round)
        return ZStack {
            DSTrackOvalShape(inset: M.line / 2).trim(from: start, to: min(end, 1)).stroke(BrandColors.accentFill, style: style)
            if end > 1 {
                DSTrackOvalShape(inset: M.line / 2).trim(from: 0, to: end - 1).stroke(BrandColors.accentFill, style: style)
            }
        }
    }

    private func symbol(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: width * M.symbolRatio, weight: .heavy))
            .foregroundStyle(color)
    }
}
