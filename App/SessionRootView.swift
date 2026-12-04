import SwiftUI

struct SessionRootView: View {
    let session: AppSession
    @Environment(\.scenePhase) private var scenePhase
    @State private var showsIntro = ProcessInfo.processInfo.environment[AppConstants.testHostEnvironmentVariable] == nil && IntroPolicy.shows()
    @State private var introSnapshot = IntroSnapshot.load()

    var body: some View {
        Group {
            if let model = session.model {
                RootView()
                    .environment(model)
                    .environment(model.notices)
                    .environment(\.exerciseFeedbackStore, model.exerciseFeedback)
                    .environment(\.exerciseNotesStore, model.exerciseNotes)
                    .modelContainer(model.container)
                    .defaultAppStorage(model.scope.defaults)
                    .id(model.scope.id)
            } else {
                AccountGateView(model: session.account)
            }
        }
        .overlay {
            if showsIntro {
                IntroView(snapshot: introSnapshot, onFinish: finishIntro).transition(.opacity)
            }
        }
        .onOpenURL { url in
            if let link = AccountLink(url: url) { session.account.pendingLink = link }
        }
        .sheet(item: Bindable(session.account).pendingLink) { link in
            AccountLinkSheet(model: session.account, link: link)
        }
        .onChange(of: session.model?.scope.id) { _, id in
            guard id != nil, scenePhase == .active else { return }
            session.model?.activate(force: true)
        }
    }

    private func finishIntro() {
        guard showsIntro else { return }
        withAnimation(.easeOut(duration: IntroConstants.finishFadeSeconds)) { showsIntro = false }
    }
}
