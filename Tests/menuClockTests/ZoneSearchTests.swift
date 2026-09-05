import Foundation
import Testing
@testable import menuClockCore

struct ZoneSearchTests {
    @Test func pequimResolvesToShanghai() {
        let hits = ZoneSearch.search("pequim")
        #expect(hits.first?.identifier == "Asia/Shanghai")
        #expect(hits.first?.score == 0)
        #expect(hits.first?.matchedName == "Pequim")
    }

    @Test func beijingResolvesToShanghai() {
        let hits = ZoneSearch.search("beijing")
        #expect(hits.first?.identifier == "Asia/Shanghai")
        #expect(hits.first?.score == 0)
        #expect(hits.first?.matchedName == "Beijing")
    }

    @Test func londresResolvesToLondon() {
        let hits = ZoneSearch.search("londres")
        #expect(hits.first?.identifier == "Europe/London")
        #expect(hits.first?.score == 0)
    }

    @Test func curitibaResolvesToSaoPauloWithOwnLabel() {
        // Apple's tzdata pruned America/Curitiba; its clock lives in
        // America/Sao_Paulo, but the label keeps the city name.
        let hits = ZoneSearch.search("curitiba")
        #expect(hits.first?.identifier == "America/Sao_Paulo")
        #expect(hits.first?.score == 0)
        #expect(hits.first?.matchedName == "Curitiba")
    }

    @Test func novaYorkMatchesWithSpace() {
        let hits = ZoneSearch.search("nova york")
        #expect(hits.first?.identifier == "America/New_York")
        #expect(hits.first?.score == 0)
    }

    @Test func assuncaoPtSpellingMatchesViaAlias() {
        let hits = ZoneSearch.search("assuncao")
        #expect(hits.first?.identifier == "America/Asuncion")
        #expect(hits.first?.score == 0)
    }

    @Test func caseAndDiacriticsAndWhitespaceFolded() {
        #expect(ZoneSearch.search("PEQUIM").first?.identifier == "Asia/Shanghai")
        #expect(ZoneSearch.search("  Beijing  ").first?.identifier == "Asia/Shanghai")
    }

    @Test func aliasCoveringNonIdentifierName() {
        #expect(ZoneSearch.search("xangai").first?.identifier == "Asia/Shanghai")
        #expect(ZoneSearch.search("").isEmpty)
    }

    @Test func limitRespected() {
        #expect(ZoneSearch.search("a", limit: 3).count <= 3)
    }
}

struct GeoSearchParsingTests {
    private let fixture = """
    {
      "results": [
        {"name": "Beijing", "latitude": 39.9, "longitude": 116.4,
         "country": "China", "admin1": "Beijing", "timezone": "Asia/Shanghai"},
        {"name": "Curitiba", "latitude": -25.4, "longitude": -49.3,
         "country": "Brazil", "timezone": "America/Curitiba"},
        {"name": "Nowhere", "latitude": 0, "longitude": 0,
         "country": "X", "timezone": "Not/AZone"}
      ]
    }
    """

    @Test func parseMapsHitsAndCanonicalizesPrunedZones() throws {
        let hits = try OnlineZoneSearchService.parse(Data(fixture.utf8))
        #expect(hits.count == 2)
        #expect(hits[0].name == "Beijing")
        #expect(hits[0].timezone == "Asia/Shanghai")
        #expect(hits[1].name == "Curitiba")
        #expect(hits[1].timezone == "America/Sao_Paulo")
    }

    @Test func parseEmptyResults() throws {
        let hits = try OnlineZoneSearchService.parse(Data(#"{"generationtime_ms":0.5}"#.utf8))
        #expect(hits.isEmpty)
    }
}
