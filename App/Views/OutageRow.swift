import SwiftUI
import IzsuKit

struct OutageRow: View {
    let outage: Outage
    let now: Date
    @Environment(AppStore.self) private var store

    var body: some View {
        let phase = outage.phase(at: now)
        let tint = phase == .ended ? Palette.secondaryInk : Palette.tint(outage.kind)

        HStack(alignment: .top, spacing: 14) {
            DropGauge(level: outage.progress(at: now), tint: tint, symbol: outage.kind.symbol)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(outage.districtName)
                        .font(.display(.headline))
                        .foregroundStyle(Palette.ink)
                    if store.follows.matches(outage) {
                        Image(systemName: "bell.fill")
                            .font(.caption)
                            .foregroundStyle(Palette.accent)
                            .accessibilityLabel("Takip ediliyor")
                    }
                    Spacer(minLength: 8)
                    Text(TimeText.status(outage, now: now))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(tint)
                        .multilineTextAlignment(.trailing)
                }
                Text(outage.areaList)
                    .font(.subheadline)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(2)
                Text("\(outage.title), \(TimeText.range(outage, now: now))")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryInk)
            }
        }
        .card(padding: 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
