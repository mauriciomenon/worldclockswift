// SPDX-License-Identifier: GPL-2.0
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

    @Test func prunedZoneAliasesResolveToCanonicalHosts() {
        // Apple's tzdata pruned these identifiers; the aliases must land on
        // the zones that carry their clocks, with the city name kept.
        #expect(ZoneSearch.search("munich").first?.identifier == "Europe/Berlin")
        #expect(ZoneSearch.search("munich").first?.matchedName == "Munich")
        #expect(ZoneSearch.search("frankfurt").first?.identifier == "Europe/Berlin")
        #expect(ZoneSearch.search("guangzhou").first?.identifier == "Asia/Shanghai")
        #expect(ZoneSearch.search("edinburgh").first?.identifier == "Europe/London")
        #expect(ZoneSearch.search("brasilia").first?.identifier == "America/Sao_Paulo")
        #expect(ZoneSearch.search("brasilia").first?.matchedName == "Brasilia")
        #expect(ZoneSearch.search("salvador").first?.identifier == "America/Bahia")
        #expect(ZoneSearch.search("salvador").first?.matchedName == "Salvador")
        #expect(ZoneSearch.search("macapa").first?.identifier == "America/Belem")
        #expect(ZoneSearch.search("wellington").first?.identifier == "Pacific/Auckland")
    }

    @Test func limitRespected() {
        #expect(ZoneSearch.search("a", limit: 3).count <= 3)
    }

    @Test func phoenixResolvesToItsOwnZone() {
        // Phoenix has no DST; aliasing it to Denver was 1h off for half
        // the year.
        let hits = ZoneSearch.search("phoenix")
        #expect(hits.first?.identifier == "America/Phoenix")
        #expect(hits.first?.score == 0)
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

    @Test func shortCopyHonorsManualDST() {
        // 2026-09-04 14:32:05 UTC == 11:32 in Sao Paulo; +1h manual DST reads 12:32.
        let fixture = Date(timeIntervalSince1970: 1_788_532_325)
        let zone = TimeZone(identifier: "America/Sao_Paulo")!
        // The wall-clock format must match what the row displays.
        #expect(CopyFormat.short.text(
            for: fixture,
            timeZone: zone,
            dstExtraSeconds: 3600
        ) == "12:32")
        // Absolute instants never shift.
        #expect(CopyFormat.epoch.text(
            for: fixture,
            timeZone: zone,
            dstExtraSeconds: 3600
        ) == "1788532325")
    }
}

struct CopyAndPrunedZoneTests {
    @Test func isoCopyHonorsManualDST() {
        // Base 11:32:05-03:00; manual +1h displays 12:32 and the pasted ISO
        // must match the displayed wall time and effective offset.
        let fixture = Date(timeIntervalSince1970: 1_788_532_325)
        let zone = TimeZone(identifier: "America/Sao_Paulo")!
        #expect(ClockFormatter.iso8601String(
            fixture, timeZone: zone, dstExtraSeconds: 3600
        ) == "2026-09-04T12:32:05-02:00")
    }

    @Test func corruptCityElementIsSkippedNotFatal() throws {
        // One bad row (manualDST as string) must not discard the good ones.
        let json = """
        {"cities":[
            {"id":"11111111-1111-1111-1111-111111111111","label":"Good","source":{"zone":"Europe/Berlin"}},
            {"id":"22222222-2222-2222-2222-222222222222","label":"Bad","source":{"zone":"Europe/Berlin"},"manualDST":"yes"}
        ]}
        """
        let state = try JSONDecoder().decode(PersistedState.self, from: Data(json.utf8))
        #expect(state.cities.count == 1)
        #expect(state.cities[0].label == "Good")
    }
}
