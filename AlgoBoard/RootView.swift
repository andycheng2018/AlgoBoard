import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        TabView {
            WhiteboardListView()
                .tabItem {
                    Label("Canvas", systemImage: "pencil.and.scribble")
                }

            NavigationStack {
                FocusTimerView()
            }
            .tabItem {
                Label("Focus", systemImage: "timer")
            }

            NavigationStack {
                TasksView()
            }
            .tabItem {
                Label("Notes", systemImage: "checklist.checked")
            }
        }
        .tint(Color.studyAccent)
        .preferredColorScheme(.dark)
        .task {
            FloatingTimerOverlayController.shared.update(session: store.timerSession)
        }
        .onChange(of: store.timerSession) { _, newValue in
            FloatingTimerOverlayController.shared.update(session: newValue)
        }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            store.refreshTimerState()
            FloatingTimerOverlayController.shared.update(session: store.timerSession)
        }
    }
}
