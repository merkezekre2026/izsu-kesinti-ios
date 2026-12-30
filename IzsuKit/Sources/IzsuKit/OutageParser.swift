import Foundation

public enum OutageError: LocalizedError, Equatable {
    case badResponse(Int)
    /// The page loaded but no outage data was found in it. Never treated as "no outages".
    case unrecognizedPage

    public var errorDescription: String? {
        switch self {
        case .badResponse(let code): return "İZSU sitesi yanıt vermedi (HTTP \(code))."
        case .unrecognizedPage: return "İZSU sayfasının yapısı değişmiş, kesintiler okunamadı."
        }
    }
}

public enum OutageParser {
    public static let timeZone = TimeZone(identifier: "Europe/Istanbul")!

    public static func parse(_ data: Data, directory: IzmirDirectory = .shared) throws -> [Outage] {
        var payload = RSCPayload(data)
        var faults = payload.value(forKey: "waterOutageData") as? [Any]
        var planned = payload.value(forKey: "plannedWaterOutageData") as? [Any]
        if faults == nil && planned == nil {
            payload = RSCPayload(RSCPayload.stream(fromHTML: String(decoding: data, as: UTF8.self)))
            faults = payload.value(forKey: "waterOutageData") as? [Any]
            planned = payload.value(forKey: "plannedWaterOutageData") as? [Any]
        }
        // Both lists are always present on a healthy page. One missing means half the data would be lost.
        guard let faults, let planned else { throw OutageError.unrecognizedPage }

        let parsedFaults = faults.compactMap { fault($0, directory) }
        let parsedPlanned = planned.compactMap { plannedWork($0, directory) }
        if (!faults.isEmpty && parsedFaults.isEmpty) || (!planned.isEmpty && parsedPlanned.isEmpty) {
            throw OutageError.unrecognizedPage
        }
        var seen = Set<String>()
        return (parsedFaults + parsedPlanned).filter { seen.insert($0.id).inserted }
    }

    // MARK: - Faults

    private static func fault(_ value: Any, _ directory: IzmirDirectory) -> Outage? {
        guard let item = value as? [String: Any],
              let start = date(item["kesintiTarihi"]),
              let end = date(item["arizaGiderilmeTarihi"])
        else { return nil }
        let rawDistrict = text(item["ilceAdi"])
        let district = (item["ilceId"] as? Int).flatMap { directory.district(id: $0) }
            ?? directory.district(named: rawDistrict)
        guard district != nil || !rawDistrict.isEmpty else { return nil }

        let ids = list(item["mahalleId"]).map { Int($0) }
        let names = list(item["mahalleler"])
        let known = Dictionary((district?.neighborhoods ?? []).map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
        // The two lists are not guaranteed to share an order, so names are resolved by ID, never zipped.
        var areas: [AffectedArea] = []
        var covered = Set<String>()
        for id in ids.compactMap({ $0 }) {
            if let name = known[id] {
                areas.append(AffectedArea(id: id, name: name))
                covered.insert(TurkishText.fold(name))
            }
        }
        for name in names where !covered.contains(TurkishText.fold(name)) {
            // Skip spelling variants when every ID was already resolved.
            if areas.count >= names.count { break }
            areas.append(AffectedArea(id: nil, name: TurkishText.titleCase(name)))
        }

        areas.sort { $0.name.compare($1.name, locale: TurkishText.locale) == .orderedAscending }

        let typeID = item["arizaTipId"] as? Int ?? 0
        let title = text(item["tip"])
        var details = text(item["aciklama"])
        if details.allSatisfy({ !$0.isLetter && !$0.isNumber }) { details = "" }
        let key = "\(district?.id ?? 0)-\(typeID)-\(Int(start.timeIntervalSince1970))-\(names.joined(separator: "+"))"
        return Outage(
            id: "ariza-" + key, kind: .fault, title: title.isEmpty ? "Arıza" : title,
            districtID: district?.id, districtName: district?.name ?? TurkishText.titleCase(rawDistrict),
            areas: areas, start: start, end: end, details: details,
            unit: text(item["birim"]).isEmpty ? nil : TurkishText.titleCase(text(item["birim"]))
        )
    }

    // MARK: - Planned works

    private static func plannedWork(_ value: Any, _ directory: IzmirDirectory) -> Outage? {
        guard let item = value as? [String: Any],
              let start = date(item["outageStartDate"]),
              let end = date(item["outageEndDate"])
        else { return nil }
        let rawDistrict = text((item["district"] as? [String: Any])?["name"])
        let district = directory.district(named: rawDistrict)
        guard district != nil || !rawDistrict.isEmpty else { return nil }

        var names = (item["neighborhoods"] as? [[String: Any]] ?? []).map { text($0["neighborhoodName"]) }
        if names.isEmpty { names = list(item["neighborhoodNames"]) }
        let known = Dictionary((district?.neighborhoods ?? []).map { (TurkishText.fold($0.name), $0) },
                               uniquingKeysWith: { a, _ in a })
        let areas = names.filter { !$0.isEmpty }.map { name in
            let match = known[TurkishText.fold(name)]
            return AffectedArea(id: match?.id, name: match?.name ?? TurkishText.titleCase(name))
        }

        var details = plainText(fromHTML: text(item["longDescription"]))
        if details.isEmpty { details = text(item["shortDescription"]) }
        let title = text(item["name"])
        let rawID = text(item["id"])
        let key = rawID.isEmpty ? "\(district?.id ?? 0)-\(Int(start.timeIntervalSince1970))" : rawID
        return Outage(
            id: "planli-" + key, kind: .planned, title: title.isEmpty ? "Planlı çalışma" : title,
            districtID: district?.id, districtName: district?.name ?? TurkishText.titleCase(rawDistrict),
            areas: areas, start: start, end: end, details: details, unit: nil
        )
    }

    // MARK: - Field helpers

    private static func text(_ value: Any?) -> String {
        (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private static func list(_ value: Any?) -> [String] {
        text(value).split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// İZSU publishes local İzmir time without a zone: "2026-12-30T19:01:00", sometimes with fractions.
    static func date(_ value: Any?) -> Date? {
        let parts = text(value).split(whereSeparator: { "-T:.".contains($0) }).prefix(6).map { Int($0) }
        guard parts.count >= 5, parts.allSatisfy({ $0 != nil }) else { return nil }
        var components = DateComponents()
        components.year = parts[0]
        components.month = parts[1]
        components.day = parts[2]
        components.hour = parts[3]
        components.minute = parts[4]
        components.second = parts.count > 5 ? parts[5] : 0
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: components)
    }

    static func plainText(fromHTML html: String) -> String {
        var text = html.replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "(?i)<br\\s*/?>|</p>|</li>|</div>", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let entities = ["&nbsp;": " ", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&rsquo;": "’",
                        "&ccedil;": "ç", "&Ccedil;": "Ç", "&ouml;": "ö", "&Ouml;": "Ö", "&uuml;": "ü", "&Uuml;": "Ü", "&amp;": "&"]
        for (entity, character) in entities {
            text = text.replacingOccurrences(of: entity, with: character)
        }
        return text.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }
}
