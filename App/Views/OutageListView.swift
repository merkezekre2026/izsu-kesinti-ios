import SwiftUI
import IzsuKit

struct OutageListView: View {
    @Environment(AppStore.self) private var store
    @State private var search = ""
    @State private var kind: OutageKind?
    @State private var district: String?
    @State private var onlyMine = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            list(now: store.now(context.date))
        }
        .background(Palette.background)
        .navigationTitle("Kesintiler")
        .searchable(text: $search, prompt: "İlçe, mahalle veya sokak")
        .toolbar {
            Menu {
                Picker("İlçe", selection: $district) {
                    Text("Tüm ilçeler").tag(String?.none)
                    ForEach(Set(store.outages.map(\.districtName)).sorted(), id: \.self) {
                        Text($0).tag(String?.some($0))
                    }
                }
                if !store.follows.isEmpty {
                    Toggle("Yalnızca takip ettiklerim", isOn: $onlyMine)
                }
            } label: {
                Label("Filtrele", systemImage: district != nil || onlyMine
                      ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
            }
        }
    }

    private func list(now: Date) -> some View {
        let filtered = store.outages.filter { outage in
            (kind == nil || outage.kind == kind)
                && (district == nil || outage.districtName == district)
                && (!onlyMine || store.follows.matches(outage))
                && outage.matches(search: search)
        }.ordered(at: now)

        return ScrollView {
            LazyVStack(spacing: 24) {
                Picker("Tür", selection: $kind) {
                    Text("Tümü").tag(OutageKind?.none)
                    Text("Arıza").tag(OutageKind?.some(.fault))
                    Text("Planlı").tag(OutageKind?.some(.planned))
                }
                .pickerStyle(.segmented)

                if filtered.isEmpty {
                    ContentUnavailableView(
                        store.snapshot == nil ? "Henüz bilgi yok" : "Eşleşen kesinti yok",
                        systemImage: store.snapshot == nil ? "wifi.exclamationmark" : "drop",
                        description: Text(store.snapshot == nil
                                          ? (store.errorMessage ?? "Yenilemek için aşağı çek.")
                                          : "Aramayı veya filtreleri değiştir."))
                }
                ForEach([OutagePhase.active, .upcoming, .ended], id: \.self) { phase in
                    let group = filtered.filter { $0.phase(at: now) == phase }
                    if !group.isEmpty {
                        OutageSection(title: title(phase), outages: group, now: now)
                    }
                }
            }
            .padding(16)
        }
        .refreshable { await store.refresh() }
    }

    private func title(_ phase: OutagePhase) -> String {
        switch phase {
        case .active: return "Sürüyor"
        case .upcoming: return "Yaklaşan"
        case .ended: return "Süresi dolan"
        }
    }
}
