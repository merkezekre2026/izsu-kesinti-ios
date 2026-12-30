import SwiftUI
import IzsuKit

struct TodayView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            content(now: store.now(context.date))
        }
        .background(Palette.background)
        .toolbar(.hidden, for: .navigationBar)
    }

    private func content(now: Date) -> some View {
        let all = store.outages.ordered(at: now)
        let active = all.filter { $0.phase(at: now) == .active }
        let upcoming = all.filter { $0.phase(at: now) == .upcoming }
        let ended = all.filter { $0.phase(at: now) == .ended }

        return ScrollView {
            VStack(spacing: 0) {
                HeroView(now: now)
                VStack(spacing: 28) {
                    if let message = store.errorMessage, store.snapshot != nil {
                        Label("\(message) Aşağıda son alınan bilgiler var.", systemImage: "wifi.exclamationmark")
                            .font(.subheadline)
                            .foregroundStyle(Palette.fault)
                            .card()
                    }
                    if store.snapshot != nil {
                        DayTimeline(outages: all, now: now)
                        OutageSection(title: "Süren kesintiler", outages: active, now: now,
                                      empty: "Şu anda süren bir kesinti görünmüyor.")
                        if !upcoming.isEmpty {
                            OutageSection(title: "Yaklaşan", outages: upcoming, now: now)
                        }
                        if !ended.isEmpty {
                            OutageSection(title: "Süresi dolan", outages: ended, now: now)
                        }
                        footer(now: now)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 24)
            }
        }
        .refreshable { await store.refresh() }
        .ignoresSafeArea(edges: .top)
    }

    @ViewBuilder
    private func footer(now: Date) -> some View {
        if let snapshot = store.snapshot {
            Text("Kaynak: izsu.gov.tr. Son güncelleme \(TimeText.moment(store.now(snapshot.fetchedAt), now: now)). Süreler İZSU'nun tahminidir.")
                .font(.footnote)
                .foregroundStyle(Palette.secondaryInk)
                .multilineTextAlignment(.center)
        }
    }
}

struct OutageSection: View {
    let title: String
    let outages: [Outage]
    let now: Date
    var empty: String?

    var body: some View {
        VStack(spacing: 10) {
            SectionTitle(title: title, count: outages.isEmpty ? nil : outages.count)
            if outages.isEmpty, let empty {
                Text(empty).foregroundStyle(Palette.secondaryInk).card()
            }
            ForEach(outages) { outage in
                NavigationLink(value: outage) { OutageRow(outage: outage, now: now) }
                    .buttonStyle(.plain)
            }
        }
    }
}
