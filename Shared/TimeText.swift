import Foundation
import IzsuKit

/// All times are shown in İzmir time, whatever the phone is set to.
enum TimeText {
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = OutageParser.timeZone
        calendar.locale = TurkishText.locale
        return calendar
    }

    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = TurkishText.locale
        formatter.timeZone = OutageParser.timeZone
        formatter.dateFormat = format
        return formatter
    }

    private static let clockFormatter = formatter("HH:mm")
    private static let dayFormatter = formatter("d MMMM EEEE")

    static func clock(_ date: Date) -> String { clockFormatter.string(from: date) }

    static func day(_ date: Date, now: Date) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                           to: calendar.startOfDay(for: date)).day ?? 0
        switch days {
        case 0: return "Bugün"
        case 1: return "Yarın"
        case -1: return "Dün"
        default: return dayFormatter.string(from: date)
        }
    }

    static func moment(_ date: Date, now: Date) -> String { "\(day(date, now: now)) \(clock(date))" }

    static func range(_ outage: Outage, now: Date) -> String {
        if calendar.isDate(outage.start, inSameDayAs: outage.end) {
            return "\(day(outage.start, now: now)) \(clock(outage.start))–\(clock(outage.end))"
        }
        return "\(moment(outage.start, now: now)) – \(moment(outage.end, now: now))"
    }

    /// "1 gün 3 sa", "2 sa 14 dk", "9 dk"
    static func duration(_ interval: TimeInterval) -> String {
        let minutes = max(0, Int((interval / 60).rounded(.up)))
        let days = minutes / 1440, hours = minutes % 1440 / 60, rest = minutes % 60
        if days > 0 { return hours > 0 ? "\(days) gün \(hours) sa" : "\(days) gün" }
        if hours > 0 { return rest > 0 ? "\(hours) sa \(rest) dk" : "\(hours) sa" }
        return "\(rest) dk"
    }

    static func status(_ outage: Outage, now: Date) -> String {
        switch outage.phase(at: now) {
        case .active: return "\(duration(outage.end.timeIntervalSince(now))) kaldı"
        case .upcoming: return "\(duration(outage.start.timeIntervalSince(now))) sonra başlayacak"
        case .ended: return outage.kind == .fault ? "Tahmini süre doldu" : "Sona erdi"
        }
    }
}
