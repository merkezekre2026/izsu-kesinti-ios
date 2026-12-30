import SwiftUI
import IzsuKit

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var store = store
        TabView(selection: $store.tab) {
            NavigationStack(path: $store.path) { TodayView().outageDestination() }
                .tabItem { Label("Bugün", systemImage: "drop.fill") }
                .tag(AppTab.today)
            NavigationStack { OutageListView().outageDestination() }
                .tabItem { Label("Kesintiler", systemImage: "list.bullet") }
                .tag(AppTab.list)
            NavigationStack { OutageMapView().outageDestination() }
                .tabItem { Label("Harita", systemImage: "map.fill") }
                .tag(AppTab.map)
            NavigationStack { FollowView() }
                .tabItem { Label("Takip", systemImage: "bell.fill") }
                .tag(AppTab.follow)
        }
        .task(id: scenePhase) {
            // Keeps data fresh for as long as the app is on screen.
            while scenePhase == .active, !Task.isCancelled {
                await store.refreshIfStale()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }
}

extension View {
    func outageDestination() -> some View {
        navigationDestination(for: Outage.self) { OutageDetailView(outage: $0) }
    }
}
