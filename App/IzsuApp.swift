import BackgroundTasks
import SwiftUI
import IzsuKit

private let refreshTaskID = "com.izsukesinti.app.refresh"

@main
struct IzsuApp: App {
    @State private var store = AppStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(Palette.accent)
                .environment(\.locale, TurkishText.locale)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { scheduleRefresh() }
        }
        .backgroundTask(.appRefresh(refreshTaskID)) {
            await scheduleRefresh()
            await store.refresh()
        }
    }

    /// iOS decides when this actually runs; 20 minutes is only the earliest.
    private func scheduleRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: refreshTaskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 20 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
