import MapKit
import SwiftUI
import IzsuKit

struct OutageMapView: View {
    @Environment(AppStore.self) private var store
    @State private var selected: District?
    @State private var position = MapCameraPosition.region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 38.53, longitude: 27.26),
        span: MKCoordinateSpan(latitudeDelta: 1.4, longitudeDelta: 2.35)))

    private struct Pin: Identifiable {
        let district: District
        let outages: [Outage]
        var id: Int { district.id }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = store.now(context.date)
            let shown = pins(at: now)
            Map(position: $position) {
                ForEach(shown) { pin in
                    Annotation(pin.district.name, coordinate: CLLocationCoordinate2D(
                        latitude: pin.district.lat, longitude: pin.district.lon)) {
                        marker(pin, now: now)
                    }
                }
            }
            .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
            .safeAreaInset(edge: .bottom) { legend(pins: shown) }
            .sheet(item: $selected) { district in
                districtSheet(district, now: now)
            }
        }
        .navigationTitle("Harita")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func pins(at now: Date) -> [Pin] {
        let current = store.outages.filter { $0.phase(at: now) != .ended }
        return Dictionary(grouping: current, by: \.districtID).compactMap { id, outages in
            id.flatMap { IzmirDirectory.shared.district(id: $0) }
                .map { Pin(district: $0, outages: outages.ordered(at: now)) }
        }.sorted { $0.id < $1.id }
    }

    private func marker(_ pin: Pin, now: Date) -> some View {
        let first = pin.outages[0]
        let neighbourhoods = Set(pin.outages.flatMap { $0.areas.map(\.name) }).count
        let size = min(72, 40 + CGFloat(neighbourhoods) * 2)
        return Button {
            selected = pin.district
        } label: {
            ZStack {
                Circle().fill(Palette.surface)
                WaveShape(level: first.phase(at: now) == .active ? max(0.15, first.progress(at: now)) : 0.1,
                          phase: 1, amplitude: size * 0.05, wavelength: size)
                    .fill(Palette.tint(first.kind).opacity(0.4))
                    .clipShape(Circle())
                Text("\(neighbourhoods)")
                    .font(.system(size: size * 0.34, weight: .heavy).width(.expanded))
                    .foregroundStyle(Palette.ink)
            }
            .frame(width: size, height: size)
            .overlay(Circle().strokeBorder(Palette.tint(first.kind), lineWidth: 3))
            .shadow(color: .black.opacity(0.25), radius: 5, y: 2)
        }
        .accessibilityLabel("\(pin.district.name), \(neighbourhoods) mahallede kesinti")
    }

    private func legend(pins: [Pin]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if pins.isEmpty {
                Text("Haritada gösterilecek süren veya yaklaşan kesinti yok.")
            } else {
                Text("Sayılar etkilenen mahalle sayısıdır. İşaretler ilçe merkezindedir.")
                HStack(spacing: 16) {
                    Label("Arıza", systemImage: "circle.fill").foregroundStyle(Palette.fault)
                    Label("Planlı", systemImage: "circle.fill").foregroundStyle(Palette.planned)
                }
            }
        }
        .font(.footnote)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(12)
    }

    private func districtSheet(_ district: District, now: Date) -> some View {
        NavigationStack {
            ScrollView {
                OutageSection(title: district.name,
                              outages: store.outages.filter { $0.districtID == district.id }.ordered(at: now),
                              now: now, empty: "Bu ilçede kayıtlı kesinti kalmadı.")
                    .padding(16)
            }
            .background(Palette.background)
            .outageDestination()
            .toolbar {
                Button("Kapat") { selected = nil }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .environment(store)
        .presentationDetents([.medium, .large])
    }
}
