import MFIT
import SwiftUI
import LoopCore

struct MFITAccountSection: View {
    let model: MFITAccountModel
    @State private var email = ""
    @State private var password = ""
    @State private var program: MFITProgram?
    @State private var days: [Int64: Int] = [:]
    @State private var confirmsDisconnect = false

    private typealias C = MFITAccountConstants
    private let schedule = StrengthSchedule()

    var body: some View {
        DSLaneGroup(title: C.sectionTitle, first: true) {
            DSLane(title: C.stateRow) {
                DSStateBadge(tone: model.isSignedIn ? .good : .neutral, text: model.isSignedIn ? MoreText.badgeConnected : MoreText.badgeDisconnected)
            }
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
        .confirmationDialog(C.disconnectTitle, isPresented: $confirmsDisconnect, titleVisibility: .visible) {
            Button(C.disconnect, role: .destructive) { model.signOut() }
            Button(C.cancel, role: .cancel) {}
        } message: {
            Text(C.disconnectMessage)
        }
        .task(id: model.revision) {
            reloadProgram()
        }
        if !model.isSignedIn {
            DSTextField(label: C.emailPlaceholder, text: $email, content: .username, keyboard: .emailAddress)
            DSTextField(label: C.passwordPlaceholder, text: $password, secure: true, content: .password)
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
        if model.isSignedIn, let program, !program.workouts.isEmpty {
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
