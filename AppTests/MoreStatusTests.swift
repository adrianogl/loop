import Foundation
import Insights
import Testing
import LoopCore
@testable import loop

@MainActor @Suite struct MoreStatusTests {
    private let monday = Day(year: 2026, month: 11, day: 30)

    private func session(_ weekday: Int, source: TrainerStrengthSource) -> TrainerStrengthSession {
        TrainerStrengthSession(weekday: weekday, group: .mobility, legLoad: .light, name: "S", source: source, intensity: .light, minutes: 20, place: .home)
    }

    private func course(_ id: String) -> SavedCourse {
        SavedCourse(id: id, name: id, garminCourseId: nil, origin: .appOnly, kind: .loop, meters: 5_000, gain: 0, points: [])
    }

    @Test func strengthShowsObjectiveAndValidityOrWeeklyCount() {
        let strength = StrengthPlan(objective: .mobility, sessions: [], start: monday, validity: .untilDate(Day(year: 2027, month: 1, day: 15)), builder: .trainer)
        #expect(MoreStatus.strength(plan: strength, ended: false, sessions: []) == "Mobilidade para corrida · até 15/01")
        #expect(MoreStatus.strength(plan: nil, ended: false, sessions: [session(2, source: .mfit), session(4, source: .mfit), session(6, source: .trainer)]) == "3×/sem")
        #expect(MoreStatus.strength(plan: nil, ended: false, sessions: []) == "Sem plano de força")
    }

    @Test func coursesCountCoursesAndBindings() {
        var library = CourseLibrary(courses: ["a", "b", "c"].map(course))
        #expect(MoreStatus.courses(library) == "3 percursos")
        library.typeBindings = [.long: "a"]
        library.dayBindings = [CourseDayBinding(weekday: 2, type: .easy, courseId: "b")]
        #expect(MoreStatus.courses(library) == "3 percursos · 2 vínculos")
        #expect(MoreStatus.courses(CourseLibrary()) == "Nenhum percurso")
    }

    @Test func watchNamesTheDeviceAndTheWeek() {
        #expect(MoreStatus.watch(kind: .garmin, onWatch: "Semana 6 no relógio") == "Garmin · Semana 6 no relógio")
        #expect(MoreStatus.watch(kind: nil, onWatch: nil) == "Garmin")
        #expect(MoreStatus.watch(kind: .appleWatch, onWatch: "Semana 6 no relógio") == "Apple Watch")
    }

    @Test func aboutShowsVersionAndLicenses() {
        #expect(MoreStatus.about(version: "1.65.0", build: "412") == "Versão 1.65.0 (412) · licenças")
        #expect(MoreStatus.about(version: "1.65.0", build: "") == "Versão 1.65.0 · licenças")
    }

    @Test func attentionWhenAConnectionWasLostOrGarminIsMissing() {
        #expect(MoreStatus.connection(connected: true, lost: false, required: true) == .connected)
        #expect(MoreStatus.connection(connected: false, lost: false, required: true) == .attention)
        #expect(MoreStatus.connection(connected: false, lost: false, required: false) == .off)
        #expect(MoreStatus.connection(connected: false, lost: true, required: false) == .attention)
        #expect(!MoreStatus.needsAttention([.connected, .off]))
        #expect(MoreStatus.needsAttention([.connected, .attention]))
    }

    @Test func connectionBadgeCarriesAMarkForEachState() {
        #expect(MoreStatus.badge(.connected) == MoreBadge(tone: .good, text: "conectado"))
        #expect(MoreStatus.badge(.attention) == MoreBadge(tone: .attention, text: "entrar de novo"))
        #expect(MoreStatus.badge(.off) == MoreBadge(tone: .neutral, text: "desconectado"))
        #expect(MoreStatus.claudeBadge(hasToken: true).tone == .good)
        #expect(MoreStatus.claudeBadge(hasToken: false).tone == .neutral)
    }

    @Test func accountHeaderJoinsSyncDevicesAndAdmin() {
        #expect(MoreStatus.account(syncTitle: nil, devices: 0, admin: false) == nil)
        #expect(MoreStatus.account(syncTitle: "sincronizado", devices: 2, admin: true) == "sincronizado · 2 aparelhos · admin")
    }

    @Test func initialsUseFirstAndLastName() {
        #expect(MoreStatus.initials("Ana Maria Souza") == "AS")
        #expect(MoreStatus.initials("ana") == "A")
        #expect(MoreStatus.initials(nil) == "?")
        #expect(MoreStatus.initials("  ") == "?")
    }
}
