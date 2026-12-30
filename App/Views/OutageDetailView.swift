import MapKit
import SwiftUI
import IzsuKit

struct OutageDetailView: View {
    let outage: Outage
    @Environment(AppStore.self) private var store
    @State private var isLive = false
    @State private var notice: String?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            // İZSU may revise the estimate while this page is open.
            page(store.outages.first { $0.id == outage.id } ?? outage, now: store.now(context.date))
        }
        .background(Palette.background)
        .navigationTitle(outage.districtName)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { isLive = LiveActivities.isRunning(outage) }
        .alert(notice ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button("Tamam", role: .cancel) {}
        }
    }

    private func page(_ outage: Outage, now: Date) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                tank(outage, now: now)
                times(outage, now: now)

                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "Etkilenen mahalleler", count: outage.areas.count)
                    FlowLayout {
                        ForEach(outage.areas, id: \.self) { area in
                            Text(area.name)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Palette.ink)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Palette.accent.opacity(0.12), in: Capsule())
                        }
                    }
                }
                .card()

                if !outage.details.isEmpty || outage.unit != nil {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(title: "İZSU açıklaması")
                        if !outage.details.isEmpty {
                            Text(outage.details).foregroundStyle(Palette.ink).textSelection(.enabled)
                        }
                        if let unit = outage.unit {
                            Text("Sorumlu birim: \(unit)").font(.footnote).foregroundStyle(Palette.secondaryInk)
                        }
                    }
                    .card()
                }

                districtMap(outage)
                actions(outage, now: now)
            }
            .padding(16)
        }
    }

    private func tank(_ outage: Outage, now: Date) -> some View {
        let phase = outage.phase(at: now)
        return VStack(alignment: .leading, spacing: 6) {
            Label(outage.title, systemImage: outage.kind.symbol).font(.headline)
            Spacer(minLength: 24)
            Text(TimeText.status(outage, now: now))
                .font(.display(.largeTitle, weight: .heavy))
                .minimumScaleFactor(0.6)
            if phase == .active {
                Text("Tahmini sürenin %\(Int(outage.progress(at: now) * 100)) kadarı geçti")
                    .font(.subheadline)
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 240, alignment: .leading)
        .background(LivingWater(level: phase == .upcoming ? 0.04 : 0.06 + 0.6 * outage.progress(at: now)))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func times(_ outage: Outage, now: Date) -> some View {
        HStack(alignment: .top) {
            moment("Kesilme", outage.start, now: now)
            moment("Tahmini gelme", outage.end, now: now)
            VStack(alignment: .leading, spacing: 4) {
                Text("Süre").font(.footnote).foregroundStyle(Palette.secondaryInk)
                Text(TimeText.duration(outage.end.timeIntervalSince(outage.start)))
                    .font(.display(.headline))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Palette.ink)
        .card()
    }

    private func moment(_ label: String, _ date: Date, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.footnote).foregroundStyle(Palette.secondaryInk)
            Text(TimeText.clock(date)).font(.display(.title2)).monospacedDigit()
            Text(TimeText.day(date, now: now)).font(.footnote)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func districtMap(_ outage: Outage) -> some View {
        if let district = outage.districtID.flatMap({ IzmirDirectory.shared.district(id: $0) }) {
            let centre = CLLocationCoordinate2D(latitude: district.lat, longitude: district.lon)
            Map(initialPosition: .region(MKCoordinateRegion(center: centre, latitudinalMeters: 12_000,
                                                             longitudinalMeters: 12_000)),
                interactionModes: []) {
                Marker("\(district.name) ilçe merkezi", systemImage: "drop.fill", coordinate: centre)
                    .tint(Palette.tint(outage.kind))
            }
            .frame(height: 170)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    private func actions(_ outage: Outage, now: Date) -> some View {
        VStack(spacing: 10) {
            if outage.phase(at: now) == .active, LiveActivities.isAvailable {
                Button {
                    toggleLive(outage)
                } label: {
                    Label(isLive ? "Kilit ekranından kaldır" : "Kilit ekranında izle",
                          systemImage: isLive ? "lock.slash" : "lock.fill")
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent)
            }
            if outage.phase(at: now) != .ended {
                Button {
                    Task {
                        notice = await Notifier.remind(outage)
                            ? "Tahmini bitiş saatinde hatırlatacağız."
                            : "Bildirim izni kapalı. Ayarlar uygulamasından açabilirsin."
                    }
                } label: {
                    Label("Bitince hatırlat", systemImage: "bell").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.bordered)
            }
            ShareLink(item: shareText(outage, now: now)) {
                Label("Paylaş", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.bordered)
            Link(destination: URL(string: "tel:185")!) {
                Label("Alo 185'i ara", systemImage: "phone").frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.bordered)
        }
        .controlSize(.large)
    }

    private func toggleLive(_ outage: Outage) {
        if isLive {
            Task { await LiveActivities.stop(outage) }
            isLive = false
        } else {
            do {
                try LiveActivities.start(outage)
                isLive = true
            } catch {
                notice = "Canlı etkinlik başlatılamadı. Ayarlardan izin verildiğinden emin ol."
            }
        }
    }

    private func shareText(_ outage: Outage, now: Date) -> String {
        // Absolute dates: "Bugün" would be wrong by the time the message is read.
        let formatter = DateFormatter()
        formatter.locale = TurkishText.locale
        formatter.timeZone = OutageParser.timeZone
        formatter.dateFormat = "d MMMM HH:mm"
        return """
        \(outage.districtName) su kesintisi (\(outage.title))
        \(formatter.string(from: outage.start)) – \(formatter.string(from: outage.end)) (tahmini)
        Mahalleler: \(outage.areaList)
        Kaynak: \(OutageService.pageURL.absoluteString)
        """
    }
}
