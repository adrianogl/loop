import SwiftUI

struct IntroView: View {
    var snapshot: IntroSnapshot
    var onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start: Date?
    @State private var lapClosed = false
    @State private var settled = false

    private typealias C = IntroConstants

    private var timeline: IntroTimeline {
        IntroTimeline(hasGauge: snapshot.score != nil && !reduceMotion)
    }

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation(paused: reduceMotion)) { context in
                IntroFrame(
                    time: start.map { context.date.timeIntervalSince($0) } ?? 0,
                    timeline: timeline,
                    snapshot: snapshot,
                    geometry: IntroGeometry(size: proxy.size),
                    landing: landing(in: proxy)
                )
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: onFinish)
        .sensoryFeedback(.impact(weight: .light), trigger: lapClosed)
        .sensoryFeedback(.impact(weight: .medium), trigger: settled)
        .task { await play() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("trAIning")
    }

    private func landing(in proxy: GeometryProxy) -> CGRect? {
        guard let frame = IntroLanding.shared.gaugeFrame, !frame.isEmpty else { return nil }
        let origin = proxy.frame(in: .global).origin
        return frame.offsetBy(dx: -origin.x, dy: -origin.y)
    }

    private func play() async {
        start = .now
        guard !reduceMotion else {
            try? await Task.sleep(for: .seconds(C.reducedMotionSeconds))
            finish()
            return
        }
        let plan = timeline
        await wait(until: plan.morphStart)
        lapClosed = true
        if plan.hasGauge {
            await wait(until: plan.settleTime)
            settled = true
        }
        await wait(until: plan.end)
        finish()
    }

    private func wait(until time: Double) async {
        let remaining = time - (start.map { Date.now.timeIntervalSince($0) } ?? 0)
        if remaining > 0 { try? await Task.sleep(for: .seconds(remaining)) }
    }

    private func finish() {
        guard !Task.isCancelled else { return }
        onFinish()
    }
}

struct IntroFrame: View {
    let time: Double
    let timeline: IntroTimeline
    let snapshot: IntroSnapshot
    let geometry: IntroGeometry
    let landing: CGRect?

    private typealias C = IntroConstants

    var body: some View {
        let drain = timeline.drain(time)
        let fly = timeline.fly(time)
        let reveal = timeline.reveal(time)
        let textFade = timeline.hasGauge ? 1 - fly : 1 - reveal
        let state = IntroTrackState(
            dim: timeline.trackDim(time), lap: timeline.lap(time), morph: timeline.morph(time), drain: drain, score: snapshot.score
        )
        ZStack {
            BrandColors.background.opacity(1 - reveal)
            Canvas { context, _ in
                IntroTrack.draw(in: &context, geometry: geometry, state: state)
            }
            .opacity(timeline.hasGauge ? 1 : 1 - reveal)
            if let score = snapshot.score, timeline.hasGauge, drain > 0 {
                let rect = IntroGeometry.interpolate(geometry.gaugeRect, geometry.landingRect(landing), fly)
                ScoreGauge(score: score, size: rect.width)
                    .position(x: rect.midX, y: rect.midY)
                    .opacity(drain * (landing == nil ? 1 - reveal : 1))
            }
            Logo(showsTagline: false, showsIcon: false, fontSize: C.wordmarkSize)
                .position(geometry.wordmarkCenter)
                .offset(y: fly * C.chipVerticalPadding)
                .opacity(textFade)
            if timeline.hasGauge, let title = snapshot.workoutTitle {
                IntroChip(title: title)
                    .position(geometry.chipCenter)
                    .opacity(min(drain, 1 - fly))
            }
        }
    }
}

private struct IntroChip: View {
    let title: String

    var body: some View {
        Text(IntroConstants.chipPrefix + title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(BrandColors.text)
            .lineLimit(1)
            .padding(.horizontal, IntroConstants.chipHorizontalPadding)
            .padding(.vertical, IntroConstants.chipVerticalPadding)
            .background(BrandColors.card, in: Capsule())
    }
}
