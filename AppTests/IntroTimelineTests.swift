import Foundation
import Testing
@testable import trAIning

@Suite struct IntroTimelineTests {
    @Test func phasesRunInOrderWithGauge() {
        let timeline = IntroTimeline(hasGauge: true)
        #expect(timeline.lapStart < timeline.morphStart)
        #expect(timeline.morphStart < timeline.drainStart)
        #expect(timeline.drainStart < timeline.settleTime)
        #expect(timeline.settleTime < timeline.flyStart)
        #expect(timeline.flyStart < timeline.revealStart)
        #expect(timeline.end >= timeline.flyStart + IntroConstants.flySeconds)
    }

    @Test func appAppearsOnlyAfterTheRingLands() {
        let timeline = IntroTimeline(hasGauge: true)
        #expect(timeline.reveal(timeline.landTime) == 0)
        #expect(timeline.fly(timeline.revealStart) == 1)
        #expect(timeline.reveal(timeline.end) == 1)
    }

    @Test func withoutGaugeTheLapFadesStraightIntoTheApp() {
        let timeline = IntroTimeline(hasGauge: false)
        let late = timeline.end
        #expect(timeline.morph(late) == 0)
        #expect(timeline.drain(late) == 0)
        #expect(timeline.fly(late) == 0)
        #expect(timeline.lap(timeline.morphStart) == 1)
        #expect(timeline.end < IntroTimeline(hasGauge: true).end)
    }

    @Test func firstFrameIsTheLaunchScreen() {
        let timeline = IntroTimeline(hasGauge: true)
        #expect(timeline.trackDim(0) == 0)
        #expect(timeline.lap(0) == 0)
        #expect(timeline.morph(0) == 0)
        #expect(timeline.reveal(0) == 0)
    }

    @Test func progressClampsAndHandlesZeroDuration() {
        #expect(IntroTimeline.progress(-1, start: 0, duration: 1) == 0)
        #expect(IntroTimeline.progress(2, start: 0, duration: 1) == 1)
        #expect(IntroTimeline.progress(0.5, start: 0, duration: 1) == 0.5)
        #expect(IntroTimeline.progress(1, start: 1, duration: 0) == 1)
        #expect(IntroTimeline.smooth(0.5) == 0.5)
    }

    @Test func snapshotFromTodayKeepsScoreAndWorkout() {
        let now = Date(timeIntervalSince1970: 1_796_400_000)
        let widget = WidgetSnapshot(score: 78, workoutTitle: "Limiar · 10 km", updatedAt: now.addingTimeInterval(-600))
        #expect(IntroSnapshot(widget: widget, now: now, calendar: Self.calendar) == IntroSnapshot(score: 78, workoutTitle: "Limiar · 10 km"))
    }

    @Test func staleSnapshotShowsNoGauge() {
        let now = Date(timeIntervalSince1970: 1_796_400_000)
        let widget = WidgetSnapshot(score: 78, workoutTitle: "Limiar · 10 km", updatedAt: now.addingTimeInterval(-2 * 86_400))
        #expect(IntroSnapshot(widget: widget, now: now, calendar: Self.calendar) == .empty)
    }

    @Test func emptyWorkoutTitleIsDropped() {
        let now = Date(timeIntervalSince1970: 1_796_400_000)
        let widget = WidgetSnapshot(score: 60, workoutTitle: "", updatedAt: now)
        #expect(IntroSnapshot(widget: widget, now: now, calendar: Self.calendar).workoutTitle == nil)
    }

    @Test func gaugeStaysClearOfTheWordmark() {
        let geometry = IntroGeometry(size: CGSize(width: 390, height: 844))
        let gaugeBottom = geometry.gaugeRect.maxY + IntroConstants.gaugeLineWidth / 2
        #expect(gaugeBottom < geometry.wordmarkCenter.y - IntroConstants.wordmarkSize / 2)
        #expect(geometry.wordmarkCenter.y + IntroConstants.wordmarkSize / 2 < geometry.chipCenter.y - IntroConstants.chipVerticalPadding * 2)
    }

    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return calendar
    }
}
