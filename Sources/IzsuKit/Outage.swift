import Foundation

public enum OutageKind: String, Codable, Sendable, CaseIterable {
    case fault, planned

    public var title: String { self == .fault ? "Arıza" : "Planlı çalışma" }
}

public enum OutagePhase: Int, Codable, Sendable, Comparable {
    case active, upcoming, ended

    public static func < (a: OutagePhase, b: OutagePhase) -> Bool { a.rawValue < b.rawValue }
}

public struct AffectedArea: Codable, Hashable, Sendable {
    /// National neighbourhood code when İZSU's code matches the directory, otherwise nil.
    public let id: Int?
    public let name: String

    public init(id: Int?, name: String) {
        self.id = id
        self.name = name
    }
}

public struct Outage: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let kind: OutageKind
    /// e.g. "Ana Boru Arızası", "Revizyon çalışması"
    public let title: String
    public let districtID: Int?
    public let districtName: String
    public let areas: [AffectedArea]
    public let start: Date
    /// Estimated by İZSU; not a guarantee.
    public let end: Date
    public let details: String
    public let unit: String?

    public init(id: String, kind: OutageKind, title: String, districtID: Int?, districtName: String,
                areas: [AffectedArea], start: Date, end: Date, details: String, unit: String?) {
        self.id = id
        self.kind = kind
        self.title = title
        self.districtID = districtID
        self.districtName = districtName
        self.areas = areas
        self.start = start
        self.end = end
        self.details = details
        self.unit = unit
    }

    public func phase(at date: Date) -> OutagePhase {
        if date < start { return .upcoming }
        return date < end ? .active : .ended
    }

    /// Share of the estimated outage that has passed, 0...1. This is the app's "water level".
    public func progress(at date: Date) -> Double {
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return date >= end ? 1 : 0 }
        return min(1, max(0, date.timeIntervalSince(start) / total))
    }

    public var areaList: String { areas.map(\.name).joined(separator: ", ") }

    public func matches(search: String) -> Bool {
        let needle = TurkishText.fold(search)
        if needle.isEmpty { return true }
        return ([districtName, title, details] + areas.map(\.name))
            .contains { TurkishText.fold($0).contains(needle) }
    }
}

public extension Array where Element == Outage {
    /// Active first (soonest restore first), then upcoming (soonest start), then ended (latest first).
    func ordered(at date: Date) -> [Outage] {
        sorted { a, b in
            let pa = a.phase(at: date), pb = b.phase(at: date)
            if pa != pb { return pa < pb }
            let ka: Date, kb: Date
            switch pa {
            case .active: (ka, kb) = (a.end, b.end)
            case .upcoming: (ka, kb) = (a.start, b.start)
            case .ended: (ka, kb) = (b.end, a.end)
            }
            return ka == kb ? a.id < b.id : ka < kb
        }
    }
}
