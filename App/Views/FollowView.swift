import SwiftUI
import UIKit
import IzsuKit

struct FollowView: View {
    @Environment(AppStore.self) private var store
    @State private var isAdding = false
    @State private var permissionDenied = false

    var body: some View {
        List {
            Section {
                ForEach(store.follows) { follow in
                    if let district = IzmirDirectory.shared.district(id: follow.districtID) {
                        NavigationLink {
                            NeighborhoodPicker(district: district)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(district.name).font(.display(.headline))
                                Text(summary(follow, district)).font(.subheadline)
                                    .foregroundStyle(.secondary).lineLimit(2)
                            }
                        }
                    }
                }
                .onDelete { store.follows.remove(atOffsets: $0) }
                Button {
                    isAdding = true
                } label: {
                    Label("Yer ekle", systemImage: "plus.circle.fill")
                }
            } header: {
                Text("Takip ettiklerin")
            } footer: {
                Text("Bugün ekranı ve bildirimler bu yerlere göre çalışır. Silmek için sola kaydır.")
            }

            Section {
                Toggle("Kesinti bildirimleri", isOn: Binding(
                    get: { store.alertsEnabled },
                    set: { wanted in
                        guard wanted else { store.alertsEnabled = false; return }
                        Task {
                            let granted = await Notifier.requestPermission()
                            store.alertsEnabled = granted
                            permissionDenied = !granted
                        }
                    }))
                if permissionDenied, let url = URL(string: UIApplication.openSettingsURLString) {
                    Link("Bildirim izni kapalı, Ayarlar'ı aç", destination: url)
                }
            } footer: {
                Text("Yeni kesinti, planlı kesintiden bir saat önce ve tahmini bitiş saatinde haber verir. Yeni kayıtlar iOS'un arka planda yenilemeye izin verdiği aralıklarla fark edilir, bu yüzden bildirim gecikebilir.")
            }

            Section {
                Link(destination: OutageService.pageURL) { Label("İZSU kesinti sayfası", systemImage: "safari") }
                Link(destination: URL(string: "tel:185")!) { Label("Alo 185", systemImage: "phone") }
            } header: {
                Text("İZSU")
            } footer: {
                Text("Bu uygulama İZSU'nun resmî uygulaması değildir. Kesinti bilgileri izsu.gov.tr'den okunur, süreler tahminidir.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .navigationTitle("Takip")
        .sheet(isPresented: $isAdding) { PlacePicker().environment(store) }
    }

    private func summary(_ follow: Followed, _ district: District) -> String {
        if follow.neighborhoodIDs.isEmpty { return "Tüm mahalleler" }
        return district.neighborhoods.filter { follow.neighborhoodIDs.contains($0.id) }
            .map(\.name).joined(separator: ", ")
    }
}

/// Finds a district or a neighbourhood anywhere in İzmir.
private struct PlacePicker: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List {
                let needle = TurkishText.fold(search)
                let districts = IzmirDirectory.shared.districts.filter {
                    needle.isEmpty || TurkishText.fold($0.name).contains(needle)
                }
                if !districts.isEmpty {
                    Section("İlçenin tamamı") {
                        ForEach(districts) { district in
                            Button(district.name) { add(district, nil) }.foregroundStyle(.primary)
                        }
                    }
                }
                if needle.count >= 2 {
                    Section("Mahalleler") {
                        ForEach(IzmirDirectory.shared.districts) { district in
                            ForEach(district.neighborhoods.filter { TurkishText.fold($0.name).contains(needle) }) { hood in
                                Button {
                                    add(district, hood)
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(hood.name).foregroundStyle(.primary)
                                        Text(district.name).font(.footnote).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Mahalle veya ilçe ara")
            .navigationTitle("Yer ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Vazgeç") { dismiss() } }
        }
    }

    private func add(_ district: District, _ hood: Neighborhood?) {
        var follows = store.follows
        if let index = follows.firstIndex(where: { $0.districtID == district.id }) {
            if let hood {
                // Already following the whole district: nothing narrower to add.
                if !follows[index].neighborhoodIDs.isEmpty { follows[index].neighborhoodIDs.insert(hood.id) }
            } else {
                follows[index].neighborhoodIDs = []
            }
        } else {
            follows.append(Followed(districtID: district.id, neighborhoodIDs: hood.map { [$0.id] } ?? []))
        }
        store.follows = follows
        dismiss()
    }
}

private struct NeighborhoodPicker: View {
    let district: District
    @Environment(AppStore.self) private var store
    @State private var search = ""

    private var selection: Set<Int> {
        store.follows.first { $0.districtID == district.id }?.neighborhoodIDs ?? []
    }

    var body: some View {
        List {
            row("Tüm mahalleler", isOn: selection.isEmpty) { set([]) }
            ForEach(district.neighborhoods.filter {
                search.isEmpty || TurkishText.fold($0.name).contains(TurkishText.fold(search))
            }) { hood in
                row(hood.name, isOn: selection.contains(hood.id)) {
                    set(selection.symmetricDifference([hood.id]))
                }
            }
        }
        .searchable(text: $search, prompt: "Mahalle ara")
        .navigationTitle(district.name)
    }

    private func row(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                if isOn { Image(systemName: "checkmark").fontWeight(.semibold) }
            }
        }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func set(_ ids: Set<Int>) {
        if let index = store.follows.firstIndex(where: { $0.districtID == district.id }) {
            store.follows[index].neighborhoodIDs = ids
        }
    }
}
