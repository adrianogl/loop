import CoreGraphics
import GarminAPI
import Metrics
import Testing
@testable import loop

@Suite struct CourseEditorTextTests {
    @Test func loopShowsTheMeasuredDistanceOnlyWhenDifferent() {
        #expect(CourseEditorText.detail(kind: .loop, measured: 18_210, nominal: 18_000) == "medido: 18,2 km")
        #expect(CourseEditorText.detail(kind: .loop, measured: 10_020, nominal: 10_000) == nil)
        #expect(CourseEditorText.detail(kind: .loop, measured: 0, nominal: 0) == nil)
    }

    @Test func outAndBackTurnsAtHalfOfTheRoundedDistance() {
        #expect(CourseEditorText.detail(kind: .outAndBack, measured: 10_080, nominal: 10_000) == "5 km de ida · vira no km 5")
        #expect(CourseEditorText.detail(kind: .outAndBack, measured: 10_700, nominal: 10_500) == "vira no km 5,25 · medido: 10,7 km")
        #expect(CourseEditorText.detail(kind: .outAndBack, measured: 11_020, nominal: 11_000) == "5,5 km de ida · vira no km 5,5")
        #expect(CourseEditorText.detail(kind: .outAndBack, measured: 6_600, nominal: 6_500) == "vira no km 3,25 · medido: 6,6 km")
        #expect(CourseEditorText.detail(kind: .outAndBack, measured: 5_520, nominal: 5_500) == "vira no km 2,75")
    }

    @Test func unknownClimbNeverBecomesANumber() {
        #expect(CourseEditorText.climbNote(.none) == nil)
        #expect(CourseEditorText.climbNote(.loading) == "Calculando a subida…")
        #expect(CourseEditorText.climbNote(.unavailable) == "Sem altitude ainda")
        let spoken = CourseEditorText.spoken(kind: .loop, measured: 18_210, nominal: 18_000, elevation: .unavailable, gain: nil)
        #expect(spoken == "18 quilômetros, medido: 18,2 km, Sem altitude ainda")
    }

    @Test func climbIsSpokenInWords() {
        let spoken = CourseEditorText.spoken(kind: .outAndBack, measured: 10_080, nominal: 10_000, elevation: .ready([]), gain: 7.4)
        #expect(spoken == "10 quilômetros, 5 km de ida · vira no km 5, 7 metros de subida total")
    }

    @Test func straightNoticeTellsWhichLegFailed() {
        #expect(CourseEditorText.straightNotice(count: 0, isLast: false) == nil)
        #expect(CourseEditorText.straightNotice(count: 2, isLast: true) == "Sem rota neste trecho. Ficou uma linha reta.")
        #expect(CourseEditorText.straightNotice(count: 1, isLast: false) == "1 trecho ficou em linha reta, sem rota.")
        #expect(CourseEditorText.straightNotice(count: 2, isLast: false) == "2 trechos ficaram em linha reta, sem rota.")
    }

    @Test func hintFollowsTheMode() {
        #expect(CourseEditorText.hint(hasStart: false, isFreehand: true, isRouting: false) == CourseEditorText.startHint)
        #expect(CourseEditorText.hint(hasStart: true, isFreehand: false, isRouting: false) == "Toque para seguir pelas ruas até o ponto")
        #expect(CourseEditorText.hint(hasStart: true, isFreehand: true, isRouting: false) == CourseEditorText.straightHint)
        #expect(CourseEditorText.hint(hasStart: true, isFreehand: false, isRouting: true) == CourseEditorText.routingHint)
    }

    @Test(arguments: [
        (CGSize(width: 440, height: 800), false, false), (CGSize(width: 1_024, height: 1_250), false, false),
        (CGSize(width: 1_366, height: 900), false, true), (CGSize(width: 1_046, height: 900), false, true),
        (CGSize(width: 760, height: 700), false, false), (CGSize(width: 860, height: 700), true, false),
        (CGSize(width: 1_366, height: 900), true, true),
    ])
    func columnsNeedALandscapeAreaWithRoomForTheMap(size: CGSize, isAccessibilitySize: Bool, isWide: Bool) {
        let layout = CourseEditorLayout(size: size, isAccessibilitySize: isAccessibilitySize)

        #expect(layout.isWide == isWide)
        #expect(layout.mapHeight < size.height)
    }

    @Test func phoneMapLeavesRoomForTheTwoButtons() {
        #expect(CourseEditorLayout(size: CGSize(width: 402, height: 740), isAccessibilitySize: false).mapHeight <= 740 * 0.4)
    }

    @Test func oneColumnLeavesRoomToScrollOutsideTheMap() {
        let layout = CourseEditorLayout(size: CGSize(width: 1_024, height: 1_250), isAccessibilitySize: false)

        #expect(layout.mapHeight <= 1_250 * 0.6)
    }
}
