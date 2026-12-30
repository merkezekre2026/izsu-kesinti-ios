import SwiftUI
import IzsuKit

/// Every outage around the present on one shared time axis, so overlaps and end times compare at a glance.
struct DayTimeline: View {
    let outages: [Outage]
    let now: Date

    private let labelWidth: CGFloat = 92
    private var window: ClosedRange<Date> { now.addingTimeInterval(-6 * 3600)...now.addingTimeInterval(12 * 3600) }

    private var visible: [Outage] {
        outages.filter { $0.end > window.lowerBound && $0.start < window.upperBound }
            .sorted { ($0.start, $0.id) < ($1.start, $1.id) }
    }

    var body: some View {
        if !visible.isEmpty {
            VStack(spacing: 10) {
                SectionTitle(title: "Saat çizelgesi")
                VStack(spacing: 4) {
                    axis
                    ForEach(visible) { row($0) }
                }
                .card(padding: 12)
            }
        }
    }

    private func position(_ date: Date, in width: CGFloat) -> CGFloat {
        let share = date.timeIntervalSince(window.lowerBound) / window.upperBound.timeIntervalSince(window.lowerBound)
        return width * CGFloat(min(1, max(0, share)))
    }

    private var axis: some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: labelWidth, height: 16)
            GeometryReader { geometry in
                ForEach([-3, 0, 4, 8], id: \.self) { hours in
                    let date = now.addingTimeInterval(Double(hours) * 3600)
                    Text(hours == 0 ? "şimdi" : TimeText.clock(date))
                        .font(.caption2.weight(hours == 0 ? .bold : .regular).monospacedDigit())
                        .foregroundStyle(hours == 0 ? Palette.ink : Palette.secondaryInk)
                        .fixedSize()
                        .position(x: position(date, in: geometry.size.width), y: 8)
                }
            }
            .frame(height: 16)
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityHidden(true)
    }

    private func row(_ outage: Outage) -> some View {
        NavigationLink(value: outage) {
            HStack(spacing: 8) {
                Text(outage.districtName)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .frame(width: labelWidth, alignment: .leading)
                GeometryReader { geometry in
                    let width = geometry.size.width
                    let start = position(outage.start, in: width)
                    let end = position(outage.end, in: width)
                    let present = position(now, in: width)
                    let tint = outage.phase(at: now) == .ended ? Palette.secondaryInk : Palette.tint(outage.kind)
                    ZStack(alignment: .leading) {
                        Capsule().fill(tint.opacity(0.28))
                            .frame(width: max(10, end - start), height: 10)
                            .offset(x: start)
                        if present > start {
                            Capsule().fill(tint)
                                .frame(width: max(10, min(end, present) - start), height: 10)
                                .offset(x: start)
                        }
                        Rectangle().fill(Palette.ink.opacity(0.55))
                            .frame(width: 1.5, height: 32)
                            .offset(x: present)
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(minHeight: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityLabel("\(outage.districtName), \(outage.kind.title), \(TimeText.range(outage, now: now))")
    }
}
