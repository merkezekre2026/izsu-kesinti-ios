import Foundation

public struct Neighborhood: Codable, Hashable, Identifiable, Sendable {
    public let id: Int
    public let name: String
}

public struct District: Codable, Hashable, Identifiable, Sendable {
    /// National district code; the same value İZSU publishes as `ilceId`.
    public let id: Int
    public let name: String
    public let lat: Double
    public let lon: Double
    public let neighborhoods: [Neighborhood]
}

/// The 30 districts of İzmir and their neighbourhoods, bundled with the app.
public struct IzmirDirectory: Sendable {
    public let districts: [District]
    private let byID: [Int: District]
    private let byName: [String: District]

    public static let shared = IzmirDirectory.load()

    public init(districts: [District]) {
        self.districts = districts.sorted {
            $0.name.compare($1.name, locale: TurkishText.locale) == .orderedAscending
        }
        byID = Dictionary(districts.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        byName = Dictionary(districts.map { (TurkishText.fold($0.name), $0) }, uniquingKeysWith: { a, _ in a })
    }

    private static func load() -> IzmirDirectory {
        guard let url = Bundle.module.url(forResource: "izmir", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let districts = try? JSONDecoder().decode([District].self, from: data)
        else { return IzmirDirectory(districts: []) }
        return IzmirDirectory(districts: districts)
    }

    public func district(id: Int) -> District? { byID[id] }
    public func district(named name: String) -> District? { byName[TurkishText.fold(name)] }
}
