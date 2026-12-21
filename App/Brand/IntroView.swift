import SwiftUI

struct IntroView: View {
    var onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var start: Date?
    @State private var hasLanding: Bool?
    @State private var lapClosed = false
    @State private var landed = false
    @State private var bounds = CGRect.zero

    private typealias C = IntroConstants

    private var timeline: IntroTimeline {
        IntroTimeline(hasLanding: hasLanding ?? true)
    }

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation(paused: reduceMotion)) { context in
                IntroFrame(
                    time: start.map { context.date.timeIntervalSince($0) } ?? 0,
                    timeline: timeline,
                    geometry: IntroGeometry(size: proxy.size),
                    landing: hasLanding == false ? nil : local(IntroLanding.shared.wordmarkFrame, in: proxy),
                    oval: hasLanding == false ? nil : local(IntroLanding.shared.ovalFrame, in: proxy)
                )
            }
        }
        .ignoresSafeArea()
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { bounds = $0 }
        .contentShape(Rectangle())
        .onTapGesture(perform: onFinish)
        .sensoryFeedback(.impact(weight: .light), trigger: lapClosed)
        .sensoryFeedback(.impact(weight: .medium), trigger: landed)
        .task(id: scenePhase == .active) {
            guard scenePhase == .active else { return }
            guard start == nil else { return onFinish() }
            await play()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LoopWordmarkConstants.name)
    }

    private var landingIsVisible: Bool {
        [IntroLanding.shared.ovalFrame, IntroLanding.shared.wordmarkFrame].contains { frame in
            guard let frame, !frame.isEmpty else { return false }
            return bounds.intersects(frame)
        }
    }

    private func local(_ target: CGRect?, in proxy: GeometryProxy) -> CGRect? {
        guard let frame = target, !frame.isEmpty else { return nil }
        let area = proxy.frame(in: .global)
        guard area.intersects(frame) else { return nil }
        return frame.offsetBy(dx: -area.minX, dy: -area.minY)
    }

    private func play() async {
        start = .now
        guard !reduceMotion else {
            try? await Task.sleep(for: .seconds(C.reducedMotionSeconds))
            finish()
            return
        }
        await wait(until: timeline.shrinkStart)
        lapClosed = true
        await wait(until: timeline.flyStart)
        hasLanding = landingIsVisible
        if hasLanding == true {
            await wait(until: timeline.landTime)
            landed = true
        }
        await wait(until: timeline.end)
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
    let geometry: IntroGeometry
    let landing: CGRect?
    var oval: CGRect?

    private typealias C = IntroConstants

    var body: some View {
        let reveal = timeline.reveal(time)
        ZStack {
            BrandColors.background.opacity(1 - reveal)
            Canvas { context, _ in draw(in: &context) }
                .opacity(landing != nil && oval == nil ? 1 : 1 - reveal)
        }
    }

    private func draw(in context: inout GraphicsContext) {
        let font = BrandFonts.display(C.wordmarkSize)
        let lead = context.resolve(Text(LoopWordmarkConstants.lead).font(font).foregroundStyle(BrandColors.text))
        let trail = context.resolve(Text(LoopWordmarkConstants.trail).font(font).foregroundStyle(BrandColors.text))
        let unbounded = CGSize(width: CGFloat.infinity, height: .infinity)
        let leadSize = lead.measure(in: unbounded)
        let trailSize = trail.measure(in: unbounded)
        let word = geometry.word(IntroWordMetrics(
            leadWidth: leadSize.width, trailWidth: trailSize.width,
            textHeight: max(leadSize.height, trailSize.height), baseline: lead.firstBaseline(in: leadSize)
        ))
        let fly = timeline.fly(time)
        if let landing, oval == nil {
            context.concatenate(IntroGeometry.flight(from: word.frame, to: landing, progress: fly))
        }
        let letters = timeline.letters(time) * (oval == nil ? 1 : 1 - fly)
        if letters > 0 {
            let slide = C.letterSlide * CGFloat(1 - letters)
            var text = context
            text.opacity = letters
            text.draw(lead, in: CGRect(origin: word.leadOrigin.applying(CGAffineTransform(translationX: slide, y: 0)), size: leadSize))
            text.draw(trail, in: CGRect(origin: word.trailOrigin.applying(CGAffineTransform(translationX: -slide, y: 0)), size: trailSize))
        }
        var lanes = IntroTrackLanes.interpolate(IntroTrackLanes(geometry: geometry), IntroTrackLanes(word: word.lanes), timeline.shrink(time))
        if let oval {
            lanes = IntroTrackLanes.interpolate(lanes, IntroTrackLanes(oval: oval), fly)
        }
        IntroTrack.draw(in: &context, lanes: lanes, lap: timeline.lap(time), runner: timeline.runner(time))
    }
}
