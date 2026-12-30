import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct Snapshot: Codable, Sendable {
    public let outages: [Outage]
    public let fetchedAt: Date

    public init(outages: [Outage], fetchedAt: Date) {
        self.outages = outages
        self.fetchedAt = fetchedAt
    }
}

/// Reads outages from İZSU's public "Arıza ve Bakım Bilgisi Sorgulama" page.
public struct OutageService: Sendable {
    public static let pageURL = URL(string: "https://izsu.gov.tr/bilgi-merkezi/ariza-ve-bakim-bilgisi-sorgulama")!

    private let cacheURL: URL?

    public init(cacheURL: URL? = OutageService.defaultCacheURL) {
        self.cacheURL = cacheURL
    }

    public static var defaultCacheURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("kesintiler.json")
    }

    public func cached() -> Snapshot? {
        guard let cacheURL, let data = try? Data(contentsOf: cacheURL) else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: data)
    }

    public func fetch() async throws -> Snapshot {
        let outages: [Outage]
        do {
            // The bare data stream is a fifth of the size of the HTML page.
            outages = try OutageParser.parse(try await download(dataOnly: true))
        } catch OutageError.unrecognizedPage {
            outages = try OutageParser.parse(try await download(dataOnly: false))
        }
        let snapshot = Snapshot(outages: outages, fetchedAt: Date())
        if let cacheURL, let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: cacheURL, options: .atomic)
        }
        return snapshot
    }

    private func download(dataOnly: Bool) async throws -> Data {
        var request = URLRequest(url: Self.pageURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
        request.setValue("IzsuKesinti/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        if dataOnly { request.setValue("1", forHTTPHeaderField: "RSC") }
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw OutageError.badResponse(status) }
        return data
    }
}
