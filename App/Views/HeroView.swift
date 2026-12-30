import SwiftUI
import IzsuKit

/// The answer to "is my water off, and when is it back?". The water rises as the estimated end nears.
struct HeroView: View {
    let now: Date
    @Environment(AppStore.self) private var store
    @ScaledMetric(relativeTo: .largeTitle) private var countdownSize: CGFloat = 54

    private struct Content {
        var place: String
        var headline: String
        var caption: String
        var level: Double
        var outage: Outage?
    }

    var body: some View {
        let content = makeContent()
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(content.place)
                    .font(.headline)
                    .lineLimit(2)
                Spacer()
                Button {
                    Task { await store.refresh() }
                } label: {
                    Group {
                        if store.isLoading {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "arrow.clockwise").font(.headline)
                        }
                    }
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.14), in: Circle())
                }
                .accessibilityLabel("Yenile")
            }

            Text(content.headline)
                .font(.system(size: countdownSize, weight: .heavy).width(.expanded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(2)
                .padding(.top, 28)
                .contentTransition(.numericText())

            Text(content.caption)
                .font(.title3.weight(.medium))
                .padding(.top, 6)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 40)

            if let outage = content.outage {
                NavigationLink(value: outage) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(outage.title), \(TimeText.range(outage, now: now))")
                                .font(.subheadline.weight(.semibold))
                            Text(areaSummary(outage)).font(.footnote).opacity(0.85).lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.bold())
                    }
                    .padding(14)
                    .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            } else if store.follows.isEmpty, store.snapshot != nil {
                Button("Mahalleni seç") { store.tab = .follow }
                    .font(.headline)
                    .foregroundStyle(Palette.deep)
                    .padding(.horizontal, 22)
                    .frame(minHeight: 48)
                    .background(.white, in: Capsule())
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.top, 64)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, minHeight: 410, alignment: .leading)
        .background(LivingWater(level: content.level))
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 32, bottomTrailingRadius: 32, style: .continuous))
    }

    /// The followed neighbourhoods come first, so they are not lost in a truncated list.
    private func areaSummary(_ outage: Outage) -> String {
        let followed = Set(store.follows.flatMap(\.neighborhoodIDs))
        let isMine = { (area: AffectedArea) in area.id.map(followed.contains) ?? false }
        return (outage.areas.filter(isMine) + outage.areas.filter { !isMine($0) })
            .map(\.name).joined(separator: ", ")
    }

    private func makeContent() -> Content {
        guard store.snapshot != nil else {
            if let message = store.errorMessage {
                return Content(place: "İzmir", headline: "Bilgi alınamadı",
                               caption: "\(message) Bağlantını kontrol edip yenile.", level: 0.1)
            }
            return Content(place: "İzmir", headline: "Bakılıyor", caption: "İZSU'dan kesintiler alınıyor.", level: 0.3)
        }
        return store.follows.isEmpty ? cityContent() : followedContent()
    }

    private func cityContent() -> Content {
        let active = store.outages.filter { $0.phase(at: now) == .active }
        let districts = Set(active.map(\.districtName)).count
        if active.isEmpty {
            return Content(place: "İzmir geneli", headline: "Sular akıyor",
                           caption: "Şu anda süren bir kesinti görünmüyor.", level: 0.42)
        }
        return Content(place: "İzmir geneli", headline: "\(active.count) kesinti",
                       caption: "\(districts) ilçede sürüyor. Seni ilgilendireni görmek için mahalleni seç.",
                       level: 0.28)
    }

    private func followedContent() -> Content {
        let names = store.follows.compactMap { IzmirDirectory.shared.district(id: $0.districtID)?.name }
        let place = names.joined(separator: ", ")
        let mine = store.mine(at: now)

        if let outage = mine.first(where: { $0.phase(at: now) == .active }) {
            return Content(place: outage.districtName,
                           headline: TimeText.duration(outage.end.timeIntervalSince(now)),
                           caption: "sonra suyun gelmesi bekleniyor",
                           level: 0.16 + 0.46 * outage.progress(at: now), outage: outage)
        }
        if let outage = mine.first(where: { $0.phase(at: now) == .upcoming }) {
            return Content(place: outage.districtName,
                           headline: TimeText.duration(outage.start.timeIntervalSince(now)),
                           caption: "sonra su kesilecek. Hazırlık için vaktin var.",
                           level: 0.5, outage: outage)
        }
        // Still listed by İZSU although the estimate has passed: do not claim the water is back.
        if let outage = mine.first(where: { $0.kind == .fault }) {
            return Content(place: outage.districtName, headline: "Süre doldu",
                           caption: "Tahmini saat geçti ama kayıt İZSU listesinde duruyor.",
                           level: 0.5, outage: outage)
        }
        return Content(place: place, headline: "Sular akıyor",
                       caption: "Takip ettiğin yerlerde bilinen bir kesinti yok.", level: 0.46)
    }
}
