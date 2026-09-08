// SPDX-License-Identifier: GPL-2.0
import Foundation
import Testing
@testable import menuClockCore

private func date(
    _ year: Int, _ month: Int, _ day: Int,
    _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0,
    in zoneIdentifier: String
) -> Date {
    var components = DateComponents()
    components.year = year
    components.month = month
    components.day = day
    components.hour = hour
    components.minute = minute
    components.second = second
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zoneIdentifier)!
    return calendar.date(from: components)!
}

private let utc = "UTC"

struct PersistenceTests {
    private func freshDefaults() -> UserDefaults {
        UserDefaults(suiteName: "test.menuClock.\(UUID().uuidString)")!
    }

    @Test func roundTripState() {
        let defaults = freshDefaults()
        var state = PersistedState()
        state.cities = [CityClock(label: "Testland", source: .zone("Europe/Berlin"))]
        state.primaryCityID = state.cities[0].id
        state.settings.flags = .decorated
        state.settings.statusFontSize = 18

        SettingsPersistence.save(state, to: defaults)
        let loaded = SettingsPersistence.load(from: defaults)

        #expect(loaded == state)
    }

    @Test func missingDataGivesDefaults() {
        let loaded = SettingsPersistence.load(from: freshDefaults())
        #expect(loaded.cities.count == 8)
        #expect(loaded.settings == .standard)
        #expect(loaded.primaryCityID == nil)
    }

    @Test func corruptBlobGivesDefaultsAndIsPreserved() {
        let defaults = freshDefaults()
        let garbage = Data("garbage".utf8)
        defaults.set(garbage, forKey: SettingsPersistence.defaultsKey)

        let loaded = SettingsPersistence.load(from: defaults)

        #expect(loaded.cities.count == 8)
        #expect(loaded.settings == .standard)
        #expect(defaults.data(forKey: SettingsPersistence.corruptKey) == garbage)
    }

    @Test func emptyJSONDecodesToDefaults() throws {
        let settings = try JSONDecoder().decode(DisplaySettings.self, from: Data("{}".utf8))
        #expect(settings == .standard)

        let state = try JSONDecoder().decode(PersistedState.self, from: Data("{}".utf8))
        #expect(state.cities.count == 8)
        #expect(state.settings == .standard)
    }

    @Test func unknownZoneInBlobFallsBackToCurrent() throws {
        let json = """
        {"cities":[{"id":"11111111-1111-1111-1111-111111111111","label":"X","source":{"zone":"Nowhere/Nowhere"}}]}
        """
        let state = try JSONDecoder().decode(PersistedState.self, from: Data(json.utf8))
        #expect(state.cities[0].timeZone == .current)
    }

    @Test func unknownEnumValueDegradesOneFieldOnly() throws {
        let json = """
        {"cities":[{"id":"22222222-2222-2222-2222-222222222222","label":"Only","source":{"zone":"Europe/Berlin"}}],
         "primaryCityID":"22222222-2222-2222-2222-222222222222",
         "settings":{"density":"vip","hourCycle":"h12","statusFontSize":18}}
        """
        let state = try JSONDecoder().decode(PersistedState.self, from: Data(json.utf8))
        #expect(state.settings.density == .classic, "settings got: \(state.settings)")
        #expect(state.settings.hourCycle == .h12)
        #expect(state.settings.statusFontSize == 18)     // valid field survives
        #expect(state.cities[0].label == "Only")         // cities untouched
        #expect(state.primaryCityID?.uuidString == "22222222-2222-2222-2222-222222222222")
    }

    @Test func sortedByOffsetHonorsManualDST() {
        let zero = CityClock(label: "Aaa", source: .zone("Europe/London"))
        var shifted = CityClock(label: "Zzz", source: .zone("Europe/London"))
        shifted.manualDST = true
        let west = CityClock(label: "Mmm", source: .zone("America/Denver"))
        let instant = date(2026, 9, 4, 12, 0, in: utc) // London +0, Denver -6

        let sorted = DefaultCities.sortedByOffset([zero, shifted, west], at: instant)
        #expect(sorted.map(\.label) == ["Zzz", "Aaa", "Mmm"])
    }
}

@MainActor
struct ClockStoreTests {
    @Test func defaultsLoadEightCitiesWithSaoPauloPrimary() {
        let store = ClockStore(defaults: UserDefaults(suiteName: "test.menuClock.\(UUID().uuidString)")!)
        #expect(store.cities.count == 8)
        #expect(store.primaryCity?.source == .zone("America/Sao_Paulo"))
        #expect(store.primaryTimeZone.identifier == "America/Sao_Paulo")
    }

    @Test func removePrimaryFallsBackToDefaultPrimary() {
        let store = ClockStore(defaults: UserDefaults(suiteName: "test.menuClock.\(UUID().uuidString)")!)
        let saoPauloID = store.primaryCity!.id
        store.setPrimaryCity(id: saoPauloID)

        store.removeCity(id: saoPauloID)

        #expect(store.primaryCity != nil)
        #expect(store.primaryCity?.source != .zone("America/Sao_Paulo"))
    }

    @Test func mutationsPersistAcrossReload() {
        let suite = "test.menuClock.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!

        let store = ClockStore(defaults: defaults)
        store.addCity(CityClock(label: "Lisboa", source: .zone("Europe/Lisbon")))
        store.applyDensity(.decorated)
        let lisboa = store.cities.first { $0.label == "Lisboa" }!
        store.setManualDST(id: lisboa.id, enabled: true)

        let reloaded = ClockStore(defaults: defaults)
        #expect(reloaded.cities.count == 9)
        #expect(reloaded.settings.density == .decorated)
        #expect(reloaded.cities.first { $0.label == "Lisboa" }?.manualDST == true)
    }

    @Test func statusLabelFollowsInjectedNow() {
        let store = ClockStore(defaults: UserDefaults(suiteName: "test.menuClock.\(UUID().uuidString)")!)
        // 2026-09-04 14:32:05 UTC == 11:32 in Sao Paulo (default primary,
        // standard settings: h24, no seconds, no date).
        store.tickForTesting(with: Date(timeIntervalSince1970: 1_788_532_325))
        #expect(store.statusLabel == "11:32")
    }

    @Test func lastCityCannotBeRemoved() {
        let store = ClockStore(defaults: UserDefaults(suiteName: "test.menuClock.\(UUID().uuidString)")!)
        while store.cities.count > 1 {
            store.removeCity(id: store.cities[0].id)
        }
        let last = store.cities[0]

        store.removeCity(id: last.id)

        #expect(store.cities.count == 1)
        #expect(store.cities[0].id == last.id)
    }

    @Test func corruptSectionIsSalvagedIndependently() throws {
        // Valid cities with an invalid settings section: cities survive.
        let json = """
        {"cities":[{"id":"11111111-1111-1111-1111-111111111111","label":"X","source":{"zone":"Europe/Berlin"}}],"settings":"garbage"}
        """
        let state = try JSONDecoder().decode(PersistedState.self, from: Data(json.utf8))
        #expect(state.cities.count == 1)
        #expect(state.cities[0].label == "X")
        #expect(state.settings == .standard)
    }

    @Test func emptyCitiesBlobIsNormalizedToDefaults() {
        let defaults = UserDefaults(suiteName: "test.menuClock.\(UUID().uuidString)")!
        defaults.set(Data(#"{"cities":[]}"#.utf8), forKey: SettingsPersistence.defaultsKey)

        let store = ClockStore(defaults: defaults)
        #expect(store.cities.count == 8) // raw decode keeps [], store normalizes
        #expect(store.primaryCity != nil)
    }

    @Test func danglingPrimaryCityIDSanitizedOnLoad() {
        let defaults = UserDefaults(suiteName: "test.menuClock.\(UUID().uuidString)")!
        let json = """
        {"cities":[{"id":"22222222-2222-2222-2222-222222222222","label":"Only","source":{"zone":"Europe/Berlin"}}],
         "primaryCityID":"99999999-9999-9999-9999-999999999999"}
        """
        defaults.set(Data(json.utf8), forKey: SettingsPersistence.defaultsKey)

        let store = ClockStore(defaults: defaults)
        #expect(store.primaryCity?.label == "Only")
        #expect(store.primaryCityID == store.cities[0].id)
    }
}
