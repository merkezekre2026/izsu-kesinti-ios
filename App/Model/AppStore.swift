import Foundation
import Observation
import WidgetKit
import IzsuKit

enum AppTab: String { case today, list, map, follow }

@MainActor @Observable
final class AppStore {
    private(set) var snapshot: Snapshot?
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    var follows: [Followed] {
        didSet {
            UserDefaults.standard.set(try? JSONEncoder().encode(follows), forKey: "follows")
            Task { await syncAlerts() }
        }
    }
    var alertsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(alertsEnabled, forKey: "alertsEnabled")
            Task { await syncAlerts() }
        }
    }

    var tab: AppTab = .today
    var path: [Outage] = []

    private let service = OutageService()
    /// Screenshot and UI testing support: shifts "now" to a fixed moment. Always zero in release builds.
    private var clockOffset: TimeInterval = 0

    init() {
        follows = UserDefaults.standard.data(forKey: "follows")
            .flatMap { try? JSONDecoder().decode([Followed].self, from: $0) } ?? []
        alertsEnabled = UserDefaults.standard.bool(forKey: "alertsEnabled")
        snapshot = service.cached()
        #if DEBUG
        applyDemoEnvironment()
        #endif
    }

    func now(_ date: Date = .now) -> Date { date.addingTimeInterval(clockOffset) }

    var outages: [Outage] { snapshot?.outages ?? [] }

    func mine(at date: Date) -> [Outage] {
        outages.filter { follows.matches($0) }.ordered(at: date)
    }

    func refresh() async {
        #if DEBUG
        if ProcessInfo.processInfo.environment["IZSU_FIXTURE"] != nil { return }
        #endif
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            snapshot = try await service.fetch()
            errorMessage = nil
            WidgetCenter.shared.reloadAllTimelines()
            await syncAlerts()
        } catch is CancellationError {
        } catch let error as URLError where error.code == .cancelled {
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refreshIfStale() async {
        if let snapshot, Date.now.timeIntervalSince(snapshot.fetchedAt) < 5 * 60 { return }
        await refresh()
    }

    private func syncAlerts() async {
        guard let snapshot else { return }
        await LiveActivities.sync(with: snapshot.outages)
        await Notifier.sync(outages: snapshot.outages, follows: follows, enabled: alertsEnabled)
    }

    #if DEBUG
    private func applyDemoEnvironment() {
        let environment = ProcessInfo.processInfo.environment
        if let path = environment["IZSU_FIXTURE"],
           let data = FileManager.default.contents(atPath: path),
           let outages = try? OutageParser.parse(data) {
            snapshot = Snapshot(outages: outages, fetchedAt: .now)
        }
        if let text = environment["IZSU_NOW"], let date = ISO8601DateFormatter().date(from: text) {
            clockOffset = date.timeIntervalSinceNow
        }
        if let text = environment["IZSU_FOLLOW"] {
            follows = text.split(separator: ",").compactMap { part in
                let ids = part.split(separator: ":").compactMap { Int($0) }
                return ids.first.map { Followed(districtID: $0, neighborhoodIDs: Set(ids.dropFirst())) }
            }
        }
        switch environment["IZSU_SCREEN"] {
        case "detail": path = outages.ordered(at: now()).prefix(1).map { $0 }
        case let name?: tab = AppTab(rawValue: name) ?? .today
        case nil: break
        }
    }
    #endif
}
