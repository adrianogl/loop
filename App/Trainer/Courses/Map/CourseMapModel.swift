import GarminAPI
import Observation

@MainActor @Observable
final class CourseMapModel {
    let plan: CourseMapPlan
    private(set) var leg = CourseMapLeg.whole
    private(set) var selected: CourseMapStage?
    private(set) var meters: Double

    init(plan: CourseMapPlan) {
        self.plan = plan
        meters = plan.initialMeters
    }

    var scene: CourseMapScene? { plan.scene(leg) }
    var framing: CourseMapFraming { CourseMapFraming(leg: leg, stage: selected?.id) }
    var cursor: GarminCoursePoint? { plan.hasAltitude ? plan.point(at: meters) : nil }
    var reading: CourseMapReading? { scene.flatMap { plan.reading(at: meters, in: $0) } }

    var framed: [GarminCoursePoint] {
        if let selected { return plan.path(of: selected) }
        guard let scene else { return [] }
        return scene.hill.isEmpty || plan.drawing.framesRest ? scene.points + scene.rest : scene.points
    }

    func choose(_ leg: CourseMapLeg) {
        self.leg = leg
        selected = nil
        if let scene { meters = CourseMapPlan.moved(meters, to: scene.range, turn: plan.drawing.turns.first) }
    }

    func toggle(_ stage: CourseMapStage) {
        guard let scene, selected?.id != stage.id, let meters = plan.meters(of: stage, in: scene.range) else {
            selected = nil
            return
        }
        selected = stage
        self.meters = meters
    }

    func move(to meters: Double) {
        guard let scene else { return }
        self.meters = CourseMapPlan.clamped(meters, to: scene.range)
    }

    func nudge(forward: Bool) {
        guard let scene else { return }
        move(to: CourseMapAxis.adjusted(meters, forward: forward, in: scene.range))
    }
}
