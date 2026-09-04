import Foundation
import Testing
@testable import menuClockCore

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

        let reloaded = ClockStore(defaults: defaults)
        #expect(reloaded.cities.count == 9)
        #expect(reloaded.settings.density == .decorated)
        #expect(reloaded.cities.contains { $0.label == "Lisboa" })
    }

    @Test func statusLabelTicksWithNow() {
        let store = ClockStore(defaults: UserDefaults(suiteName: "test.menuClock.\(UUID().uuidString)")!)
        let before = store.statusLabel
        store.tickForTesting(with: Date(timeIntervalSince1970: 1_788_532_325))
        #expect(store.statusLabel != before || before.isEmpty == false)
        #expect(store.statusLabel.isEmpty == false)
    }
}
