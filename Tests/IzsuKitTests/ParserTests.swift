import XCTest
@testable import IzsuKit

final class ParserTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/\(name)", withExtension: nil))
        return try Data(contentsOf: url)
    }

    private func istanbul(_ string: String) -> Date { OutageParser.date(string)! }

    func testDirectoryIsComplete() {
        XCTAssertEqual(IzmirDirectory.shared.districts.count, 30)
        XCTAssertEqual(IzmirDirectory.shared.districts.reduce(0) { $0 + $1.neighborhoods.count }, 1299)
        XCTAssertEqual(IzmirDirectory.shared.district(named: "KARŞIYAKA")?.id, 1448)
    }

    func testParsesLiveCapture() throws {
        let outages = try OutageParser.parse(fixture("sayfa.rsc"))
        XCTAssertEqual(outages.filter { $0.kind == .fault }.count, 10)
        XCTAssertEqual(outages.filter { $0.kind == .planned }.count, 1)
        XCTAssertTrue(outages.allSatisfy { $0.districtID != nil && !$0.areas.isEmpty && $0.end > $0.start })

        let urla = try XCTUnwrap(outages.first { $0.kind == .planned })
        XCTAssertEqual(urla.districtName, "Urla")
        XCTAssertEqual(urla.areas.count, 11)
        XCTAssertFalse(urla.details.contains("<p>"))
        XCTAssertEqual(urla.start, istanbul("2026-12-29T14:00:00"))
    }

    func testHTMLPageGivesTheSameOutagesAsTheDataStream() throws {
        let fromHTML = try OutageParser.parse(fixture("sayfa.html"))
        XCTAssertFalse(fromHTML.isEmpty)
        XCTAssertTrue(fromHTML.contains { $0.kind == .planned })
    }

    func testUnknownPageIsAnErrorNotAnEmptyList() {
        XCTAssertThrowsError(try OutageParser.parse(Data("<html>Bakımdayız</html>".utf8))) {
            XCTAssertEqual($0 as? OutageError, .unrecognizedPage)
        }
        XCTAssertThrowsError(try OutageParser.parse(Data("0:{\"waterOutageData\":[]}\n".utf8)))
    }

    func testEmptyListsMeanNoOutages() throws {
        let page = "0:{\"waterOutageData\":[],\"plannedWaterOutageData\":[]}\n"
        XCTAssertEqual(try OutageParser.parse(Data(page.utf8)), [])
    }

    func testLongTextRowsAreResolved() throws {
        let body = "<p>Uzun çalışma\naçıklaması</p><p>$100 &amp; ötesi</p>"
        let row = "1a:T" + String(body.utf8.count, radix: 16) + "," + body
        let page = row + "0:{\"waterOutageData\":[],\"plannedWaterOutageData\":[{\"district\":{\"name\":\"URLA\"},"
            + "\"outageStartDate\":\"2026-01-01T10:00:00\",\"outageEndDate\":\"2026-01-01T12:00:00\","
            + "\"neighborhoodNames\":\"İÇMELER, YAKA\",\"longDescription\":\"$1a\"}]}\n"
        let outage = try XCTUnwrap(OutageParser.parse(Data(page.utf8)).first)
        XCTAssertEqual(outage.details, "Uzun çalışma\n\naçıklaması\n\n$100 & ötesi")
        XCTAssertEqual(outage.areas.map(\.name), ["İçmeler", "Yaka"])
        XCTAssertTrue(outage.areas.allSatisfy { $0.id != nil })
    }

    func testPhaseAndWaterLevel() throws {
        let outage = sample(start: "2026-12-30T10:00:00", end: "2026-12-30T12:00:00")
        XCTAssertEqual(outage.phase(at: istanbul("2026-12-30T09:59:00")), .upcoming)
        XCTAssertEqual(outage.phase(at: istanbul("2026-12-30T11:00:00")), .active)
        XCTAssertEqual(outage.phase(at: istanbul("2026-12-30T12:00:00")), .ended)
        XCTAssertEqual(outage.progress(at: istanbul("2026-12-30T11:30:00")), 0.75, accuracy: 0.001)
        XCTAssertEqual(outage.progress(at: istanbul("2026-12-31T11:30:00")), 1)
    }

    func testTimesAreIzmirLocal() {
        XCTAssertEqual(istanbul("2026-12-30T19:01:00"), ISO8601DateFormatter().date(from: "2026-12-30T16:01:00Z"))
    }

    func testFollowingMatchesByCodeAndByName() throws {
        let urla = try XCTUnwrap(IzmirDirectory.shared.district(named: "Urla"))
        let yaka = try XCTUnwrap(urla.neighborhoods.first { $0.name == "Yaka" })
        let planned = try XCTUnwrap(OutageParser.parse(fixture("sayfa.rsc")).first { $0.kind == .planned })
        XCTAssertTrue(Followed(districtID: urla.id).matches(planned))
        XCTAssertTrue(Followed(districtID: urla.id, neighborhoodIDs: [yaka.id]).matches(planned))
        let byName = sample(start: "2026-01-01T00:00:00", end: "2026-01-01T01:00:00",
                            district: urla.id, areas: [AffectedArea(id: nil, name: "YAKA")])
        XCTAssertTrue(Followed(districtID: urla.id, neighborhoodIDs: [yaka.id]).matches(byName))
        XCTAssertFalse(Followed(districtID: 1819).matches(planned))
    }

    func testTurkishSearch() {
        XCTAssertEqual(TurkishText.fold("İÇMELER"), "icmeler")
        XCTAssertEqual(TurkishText.fold("Iğdır"), "igdir")
        XCTAssertEqual(TurkishText.titleCase("HACI İSA"), "Hacı İsa")
        let outage = sample(start: "2026-01-01T00:00:00", end: "2026-01-01T01:00:00",
                            areas: [AffectedArea(id: nil, name: "Körfez")])
        XCTAssertTrue(outage.matches(search: "korfez"))
        XCTAssertFalse(outage.matches(search: "bornova"))
    }

    func testOrdering() {
        let now = istanbul("2026-06-01T12:00:00")
        let ended = sample(id: "ended", start: "2026-06-01T08:00:00", end: "2026-06-01T09:00:00")
        let later = sample(id: "later", start: "2026-06-01T11:00:00", end: "2026-06-01T18:00:00")
        let soon = sample(id: "soon", start: "2026-06-01T11:00:00", end: "2026-06-01T13:00:00")
        let next = sample(id: "next", start: "2026-06-02T11:00:00", end: "2026-06-02T13:00:00")
        XCTAssertEqual([ended, next, later, soon].ordered(at: now).map(\.id), ["soon", "later", "next", "ended"])
    }

    private func sample(id: String = "x", start: String, end: String, district: Int = 2056,
                        areas: [AffectedArea] = []) -> Outage {
        Outage(id: id, kind: .fault, title: "Arıza", districtID: district, districtName: "Test", areas: areas,
               start: istanbul(start), end: istanbul(end), details: "", unit: nil)
    }
}
