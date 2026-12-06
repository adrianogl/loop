import CoreGraphics
import Foundation
import Testing
@testable import trAIning

@Suite struct IntroTimelineTests {
    @Test func phasesRunInOrder() {
        let timeline = IntroTimeline(hasLanding: true)
        #expect(timeline.lapStart < timeline.shrinkStart)
        #expect(timeline.shrinkStart < timeline.lettersStart)
        #expect(timeline.lettersStart < timeline.flyStart)
        #expect(timeline.flyStart < timeline.revealStart)
        #expect(timeline.revealStart < timeline.landTime)
        #expect(timeline.end > timeline.landTime)
    }

    @Test func lettersAppearOnlyWhileTheTrackShrinks() {
        let timeline = IntroTimeline(hasLanding: true)
        #expect(timeline.letters(timeline.shrinkStart) == 0)
        #expect(timeline.shrink(timeline.lettersStart) > 0)
        #expect(timeline.letters(timeline.flyStart) == 1)
    }

    @Test func runnerFadesBeforeTheWordLands() {
        let timeline = IntroTimeline(hasLanding: true)
        #expect(timeline.runner(timeline.flyStart) == 1)
        #expect(timeline.runner(timeline.landTime) == 0)
        #expect(timeline.fly(timeline.landTime) == 1)
    }

    @Test func withoutLandingTheWordFadesInPlace() {
        let timeline = IntroTimeline(hasLanding: false)
        #expect(timeline.fly(timeline.end) == 0)
        #expect(timeline.revealStart == timeline.flyStart)
        #expect(timeline.end < IntroTimeline(hasLanding: true).end)
    }

    @Test func firstFrameIsTheLaunchScreen() {
        let timeline = IntroTimeline(hasLanding: true)
        #expect(timeline.lap(0) == 0)
        #expect(timeline.shrink(0) == 0)
        #expect(timeline.letters(0) == 0)
        #expect(timeline.reveal(0) == 0)
        #expect(timeline.runner(0) == 1)
    }

    @Test func progressClampsAndHandlesZeroDuration() {
        #expect(IntroTimeline.progress(-1, start: 0, duration: 1) == 0)
        #expect(IntroTimeline.progress(2, start: 0, duration: 1) == 1)
        #expect(IntroTimeline.progress(0.5, start: 0, duration: 1) == 0.5)
        #expect(IntroTimeline.progress(1, start: 1, duration: 0) == 1)
        #expect(IntroTimeline.smooth(0.5) == 0.5)
    }

    @Test func wordCentersItsTrackOnTheLaunchTrack() {
        let geometry = IntroGeometry(size: CGSize(width: 393, height: 852))
        let word = geometry.word(IntroWordMetrics(leadWidth: 20, trailWidth: 90, textHeight: 72, baseline: 58))
        #expect(abs(word.lanes.outer.midX - geometry.outer.midX) < 0.001)
        #expect(abs(word.lanes.outer.midY - geometry.outer.midY) < 0.001)
        #expect(word.leadOrigin.x + 20 < word.lanes.outer.minX)
        #expect(word.trailOrigin.x > word.lanes.outer.maxX)
        #expect(word.lanes.outer.width < geometry.outer.width)
    }

    @Test func flightEndsOnTheHeaderWordmark() {
        let word = CGRect(x: 100, y: 400, width: 200, height: 72)
        let target = CGRect(x: 70, y: 60, width: 73, height: 26)
        let landed = word.applying(IntroGeometry.flight(from: word, to: target, progress: 1))
        #expect(abs(landed.minX - target.minX) < 0.001)
        #expect(abs(landed.width - target.width) < 0.001)
        #expect(abs(landed.midY - target.midY) < 0.001)
        #expect(word.applying(IntroGeometry.flight(from: word, to: target, progress: 0)) == word)
    }
}
