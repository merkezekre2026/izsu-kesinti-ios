import Foundation
import UserNotifications
import IzsuKit

/// Local notifications for followed places. No server: they are scheduled from the last fetched data.
enum Notifier {
    private static let seenKey = "seenOutageIDs"

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func sync(outages: [Outage], follows: [Followed], enabled: Bool) async {
        let center = UNUserNotificationCenter.current()
        let automatic = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix("start-") || $0.hasPrefix("end-") }
        center.removePendingNotificationRequests(withIdentifiers: automatic)
        guard enabled else { return }

        let now = Date.now
        let mine = outages.filter { follows.matches($0) && $0.end > now }.ordered(at: now)
        var seen = Set(UserDefaults.standard.stringArray(forKey: seenKey) ?? [])

        for outage in mine where !seen.contains(outage.id) {
            await add("new-" + outage.id, title: "\(outage.districtName): su kesintisi",
                      body: "\(TimeText.range(outage, now: now)). \(outage.areaList)", at: nil)
        }
        seen.formUnion(mine.map(\.id))
        UserDefaults.standard.set(Array(seen.intersection(outages.map(\.id))), forKey: seenKey)

        // iOS keeps at most 64 pending requests.
        for outage in mine.prefix(30) {
            let warning = outage.start.addingTimeInterval(-3600)
            if warning > now {
                await add("start-" + outage.id, title: "\(outage.districtName): 1 saat sonra su kesilecek",
                          body: outage.areaList, at: warning)
            }
            await add("end-" + outage.id, title: "\(outage.districtName): suyun gelmiş olması bekleniyor",
                      body: "İZSU'nun tahmini bitiş saati doldu. \(outage.areaList)", at: outage.end)
        }
    }

    /// A one-off reminder the user sets from an outage's page.
    static func remind(_ outage: Outage) async -> Bool {
        guard await requestPermission(), outage.end > .now else { return false }
        await add("manual-" + outage.id, title: "\(outage.districtName): tahmini süre doldu",
                  body: outage.areaList, at: outage.end)
        return true
    }

    private static func add(_ id: String, title: String, body: String, at date: Date?) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = date.map {
            UNTimeIntervalNotificationTrigger(timeInterval: max(1, $0.timeIntervalSinceNow), repeats: false)
        }
        try? await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
