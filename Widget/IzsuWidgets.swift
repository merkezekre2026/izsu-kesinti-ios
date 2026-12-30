import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit
import IzsuKit

@main
struct IzsuWidgets: WidgetBundle {
    var body: some Widget {
        StatusWidget()
        OutageLiveActivity()
    }
}

// MARK: - Configuration

struct DistrictEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "İlçe"
    static var defaultQuery = DistrictQuery()

    let id: Int
    let name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct DistrictQuery: EntityQuery {
    func entities(for identifiers: [Int]) async throws -> [DistrictEntity] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [DistrictEntity] {
        IzmirDirectory.shared.districts.map { DistrictEntity(id: $0.id, name: $0.name) }
    }
}

struct DistrictIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "İlçe seç"
    static var description = IntentDescription("Boş bırakırsan tüm İzmir gösterilir.")

    @Parameter(title: "İlçe")
    var district: DistrictEntity?
}

// MARK: - Timeline

struct StatusEntry: TimelineEntry {
    let date: Date
    let place: String
    /// nil when nothing could be loaded: never shown as "no outage".
    let outages: [Outage]?

    var current: Outage? {
        outages?.ordered(at: date).first { $0.phase(at: date) != .ended }
    }
}

struct StatusProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> StatusEntry {
        StatusEntry(date: .now, place: "İzmir", outages: [])
    }

    func snapshot(for configuration: DistrictIntent, in context: Context) async -> StatusEntry {
        await entry(configuration)
    }

    func timeline(for configuration: DistrictIntent, in context: Context) async -> Timeline<StatusEntry> {
        let first = await entry(configuration)
        let entries = (0..<8).map { step in
            StatusEntry(date: first.date.addingTimeInterval(Double(step) * 15 * 60),
                        place: first.place, outages: first.outages)
        }
        return Timeline(entries: entries, policy: .after(first.date.addingTimeInterval(30 * 60)))
    }

    private func entry(_ configuration: DistrictIntent) async -> StatusEntry {
        let service = OutageService()
        var snapshot = try? await service.fetch()
        // Old cached data is worse than an honest "not available".
        if snapshot == nil, let cached = service.cached(), Date.now.timeIntervalSince(cached.fetchedAt) < 2 * 3600 {
            snapshot = cached
        }
        let district = configuration.district
        let outages = snapshot?.outages.filter { district == nil || $0.districtID == district?.id }
        return StatusEntry(date: .now, place: district?.name ?? "İzmir", outages: outages)
    }
}

// MARK: - Views

struct StatusWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "status", intent: DistrictIntent.self, provider: StatusProvider()) {
            StatusWidgetView(entry: $0)
        }
        .configurationDisplayName("Su durumu")
        .description("Seçtiğin ilçedeki su kesintisi.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
    }
}

struct StatusWidgetView: View {
    let entry: StatusEntry
    @Environment(\.widgetFamily) private var family

    private var headline: String {
        guard entry.outages != nil else { return "Bilgi yok" }
        guard let outage = entry.current else { return "Sular akıyor" }
        let target = outage.phase(at: entry.date) == .active ? outage.end : outage.start
        return TimeText.duration(target.timeIntervalSince(entry.date))
    }

    private var caption: String {
        guard entry.outages != nil else { return "Uygulamayı açıp yenile" }
        guard let outage = entry.current else { return "Bilinen kesinti yok" }
        return outage.phase(at: entry.date) == .active ? "sonra su bekleniyor" : "sonra kesilecek"
    }

    private var level: Double {
        guard entry.outages != nil else { return 0.05 }
        guard let outage = entry.current else { return 0.4 }
        return outage.phase(at: entry.date) == .active ? 0.08 + 0.4 * outage.progress(at: entry.date) : 0.45
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: entry.current?.progress(at: entry.date) ?? 0) {
                Image(systemName: entry.current == nil ? "drop.fill" : "drop.degreesign.slash.fill")
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .containerBackground(.clear, for: .widget)
            .accessibilityLabel("\(entry.place): \(headline) \(caption)")
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text(entry.current?.districtName ?? entry.place).font(.headline)
                Text("\(headline) \(caption)").font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(.clear, for: .widget)
        default:
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.current?.districtName ?? entry.place).font(.subheadline.weight(.semibold))
                Spacer()
                Text(headline)
                    .font(.system(.title, weight: .heavy).width(.expanded))
                    .minimumScaleFactor(0.5)
                    .lineLimit(2)
                Text(caption).font(.footnote)
                if family == .systemMedium, let outage = entry.current {
                    Text(outage.areaList).font(.caption).opacity(0.85).lineLimit(1)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(for: .widget) {
                ZStack {
                    Palette.deep
                    WaveShape(level: level, phase: 1.4, amplitude: 5, wavelength: 150).fill(Palette.gulf)
                }
            }
        }
    }
}

// MARK: - Live Activity

struct OutageLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: OutageActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(context.attributes.district, systemImage: "drop.fill").font(.headline)
                    Spacer()
                    countdown(context.state).font(.title2.weight(.bold).monospacedDigit())
                }
                progress(context.state)
                Text(context.isStale ? "Tahmini süre doldu" : context.attributes.areas)
                    .font(.footnote)
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(16)
            .activityBackgroundTint(Palette.deep)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.district, systemImage: "drop.fill").font(.headline)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdown(context.state).font(.headline.monospacedDigit())
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        progress(context.state)
                        Text(context.attributes.areas).font(.footnote).lineLimit(1)
                    }
                }
            } compactLeading: {
                Image(systemName: "drop.fill").foregroundStyle(Palette.shallow)
            } compactTrailing: {
                countdown(context.state).monospacedDigit().frame(maxWidth: 56)
            } minimal: {
                Image(systemName: "drop.fill").foregroundStyle(Palette.shallow)
            }
        }
    }

    private func countdown(_ state: OutageActivityAttributes.ContentState) -> some View {
        Text(timerInterval: min(state.start, state.end)...state.end, countsDown: true)
            .multilineTextAlignment(.trailing)
    }

    private func progress(_ state: OutageActivityAttributes.ContentState) -> some View {
        ProgressView(timerInterval: min(state.start, state.end)...state.end, countsDown: false) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .tint(Palette.shallow)
    }
}
