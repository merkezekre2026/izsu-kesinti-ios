import Foundation

/// A district the user follows. An empty neighbourhood set means the whole district.
public struct Followed: Codable, Hashable, Identifiable, Sendable {
    public var districtID: Int
    public var neighborhoodIDs: Set<Int>
    public var id: Int { districtID }

    public init(districtID: Int, neighborhoodIDs: Set<Int> = []) {
        self.districtID = districtID
        self.neighborhoodIDs = neighborhoodIDs
    }

    public func matches(_ outage: Outage, in directory: IzmirDirectory = .shared) -> Bool {
        guard outage.districtID == districtID else { return false }
        if neighborhoodIDs.isEmpty { return true }
        if outage.areas.contains(where: { $0.id.map(neighborhoodIDs.contains) ?? false }) { return true }
        // Planned works use a different neighbourhood code, so fall back to the name.
        let followedNames = Set((directory.district(id: districtID)?.neighborhoods ?? [])
            .filter { neighborhoodIDs.contains($0.id) }
            .map { TurkishText.fold($0.name) })
        return outage.areas.contains { followedNames.contains(TurkishText.fold($0.name)) }
    }
}

public extension Array where Element == Followed {
    func matches(_ outage: Outage) -> Bool { contains { $0.matches(outage) } }
}
