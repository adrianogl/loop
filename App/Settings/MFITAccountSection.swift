import MFIT
import SwiftUI
import LoopCore

struct MFITAccountSection: View {
    let app: AppModel
    @State private var email = ""
    @State private var password = ""
    @State private var program: MFITProgram?
    @State private var days: [Int64: Int] = [:]
    @State private var confirmsDisconnect = false

    private typealias C = MFITAccountConstants
    private let schedule = StrengthSchedule()
    private var model: MFITAccountModel { app.mfitAccount }
    private var isPaused: Bool { app.trainer.isMFITPaused }
    private var badge: MoreBadge { MoreStatus.badge(app.moreConnectionState(.mfit) ?? .off) }

    var body: some View {
        DSLaneGroup(title: C.sectionTitle, first: true) {
            DSLane(title: C.stateRow) {
                DSStateBadge(tone: badge.tone, text: badge.text)
            }
            if model.isSignedIn { pauseLanes }
        }
        .toolbar {
            if model.isSignedIn {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(C.disconnect, role: .destructive) { confirmsDisconnect = true }
                    } label: {
                        Image(systemName: TrainerPlanScreenConstants.menuSymbol)
                    }
                }
            }
        }
        .dsConfirmation(isPresented: $confirmsDisconnect, content: C.disconnectConfirmation) { model.signOut() }
        .task(id: model.revision) {
            reloadProgram()
        }
        if !model.isSignedIn {
            DSLaneGroup {
                DSFieldLane(placeholder: C.emailPlaceholder, text: $email, content: .username, keyboard: .emailAddress)
                DSFieldLane(placeholder: C.passwordPlaceholder, text: $password, secure: true, content: .password)
            }
            Button(model.isWorking ? C.signingIn : C.signIn) {
                Task {
                    await model.signIn(email: email, password: password)
                    password = ""
                }
            }
            .buttonStyle(.ds(.primary))
            .disabled(model.isWorking || email.isEmpty || password.isEmpty)
        }
        if let message = model.message {
            DSStatusLine(tone: .bad, text: message)
        }
        if model.isSignedIn, isPaused {
            Text(returnDay == nil ? C.returnManualNote : C.returnDateNote).font(.footnote).foregroundStyle(BrandColors.dim)
        }
        if model.isSignedIn, !isPaused, let program, !program.workouts.isEmpty {
            DSLaneGroup(title: C.daysTitle) {
                ForEach(program.workouts) { workout in
                    DSLane(title: workout.title) {
                        Picker(workout.title, selection: dayBinding(workout)) {
                            Text(C.noDay).tag(StrengthConstants.noWeekday)
                            ForEach(WeekStart.current.isoWeekdays.map { $0 - 1 }, id: \.self) { index in
                                Text(C.weekdayNames[index]).tag(index)
                            }
                        }
                        .labelsHidden()
                        .tint(days[workout.id] == StrengthConstants.noWeekday ? BrandColors.dim : BrandColors.text)
                    }
                }
            }
            Text(C.daysFooter).font(.footnote).foregroundStyle(BrandColors.dim)
        }
        Text(C.footer).font(.footnote).foregroundStyle(BrandColors.dim)
    }

    private var returnDay: Day? {
        app.trainer.mfitPauses.current(on: app.trainer.currentDay)?.end
    }

    @ViewBuilder
    private var pauseLanes: some View {
        let today = app.trainer.currentDay
        DSLaneToggle(title: C.useWorkouts, detail: isPaused ? C.useWorkoutsOff : C.useWorkoutsOn, isOn: Binding(
            get: { !isPaused },
            set: { app.setMFITPaused(!$0, until: MFITReturnOptions.dates(today: today).first) }
        ))
        if isPaused {
            DSLane(title: C.returnRow) {
                Picker(C.returnRow, selection: Binding(get: { returnDay }, set: { app.setMFITPaused(true, until: $0) })) {
                    ForEach(MFITReturnOptions.choices(today: today, selected: returnDay), id: \.self) { day in
                        Text(TrainerText.returnDay(day)).tag(Day?.some(day))
                    }
                    Text(C.returnManual).tag(Day?.none)
                }
                .labelsHidden()
                .tint(BrandColors.accent)
            }
        }
    }

    private func dayBinding(_ workout: MFITWorkout) -> Binding<Int> {
        Binding(
            get: { days[workout.id] ?? StrengthConstants.noWeekday },
            set: { value in
                schedule.setWeekday(value == StrengthConstants.noWeekday ? nil : value, for: workout)
                days[workout.id] = value
            }
        )
    }

    private func reloadProgram() {
        program = StrengthProgramStore().load().program
        days = Dictionary(uniqueKeysWithValues: (program?.workouts ?? []).map { ($0.id, schedule.weekday(for: $0) ?? StrengthConstants.noWeekday) })
    }
}
