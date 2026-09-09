// SPDX-License-Identifier: GPL-2.0
import Foundation
import os

/// Everything persisted, as one Codable blob (UserDefaults, ~1 KB).
/// Decode is lenient: missing fields fall back to defaults so adding a
/// setting never invalidates an old blob. Incompatible shape changes bump
/// the key suffix instead.
public struct PersistedState: Codable, Hashable, Sendable {
    public var schemaVersion: Int
    public var cities: [CityClock]
    public var primaryCityID: UUID?
    public var settings: DisplaySettings

    public init(
        schemaVersion: Int = DisplaySettings.currentSchemaVersion,
        cities: [CityClock] = DefaultCities.make(),
        primaryCityID: UUID? = nil,
        settings: DisplaySettings = .standard
    ) {
        self.schemaVersion = schemaVersion
        self.cities = cities
        self.primaryCityID = primaryCityID
        self.settings = settings
    }

    /// Each section decodes independently: a corrupt section falls back to
    /// its defaults while the remaining sections are still salvaged.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion)
            ?? DisplaySettings.currentSchemaVersion

        // try? flattens the optional: nil covers both a thrown error and an
        // absent key, so each missing/corrupt section falls back alone.
        // Cities decode element-wise: one corrupt row must not discard the
        // whole list.
        if var list = try? container.nestedUnkeyedContainer(forKey: .cities) {
            // Bounded by the element count: a failing element decode may not
            // advance the container, and each throw is expensive under the
            // test runner's backtrace hook.
            let total = max(list.count ?? 0, 0)
            var decoded: [CityClock] = []
            decoded.reserveCapacity(total)
            for _ in 0..<total {
                if list.isAtEnd { break }
                if let city = try? list.decode(CityClock.self) {
                    decoded.append(city)
                }
            }
            self.cities = decoded.isEmpty ? DefaultCities.make() : decoded
        } else {
            self.cities = DefaultCities.make()
        }

        primaryCityID = try? container.decodeIfPresent(UUID.self, forKey: .primaryCityID)

        if let settings = try? container.decodeIfPresent(DisplaySettings.self, forKey: .settings) {
            self.settings = settings
        } else {
            self.settings = .standard
        }
    }
}

public enum SettingsPersistence {
    private static let logger = Logger(
        subsystem: LogInfo.subsystem, category: "persistence"
    )

    /// Bump the "v1" suffix when PersistedState changes incompatibly.
    public static let defaultsKey = "menuClock.settings.v1"
    public static let corruptKey = defaultsKey + ".corrupt"

    public static func save(_ state: PersistedState, to defaults: UserDefaults) {
        do {
            let data = try JSONEncoder().encode(state)
            defaults.set(data, forKey: defaultsKey)
        } catch {
            // Unreachable with the current plain structs; logged loudly in
            // case a future field reintroduces it.
            logger.error("Failed to encode settings: \(String(describing: error), privacy: .public)")
        }
    }

    /// Never throws: unreadable data is backed up under `corruptKey`
    /// (recoverable by hand) and defaults are returned.
    public static func load(from defaults: UserDefaults) -> PersistedState {
        guard let data = defaults.data(forKey: defaultsKey) else {
            return PersistedState()
        }
        do {
            return try JSONDecoder().decode(PersistedState.self, from: data)
        } catch {
            logger.error(
                "Settings blob unreadable, backed up and reset: \(String(describing: error), privacy: .public)"
            )
            defaults.set(data, forKey: corruptKey)
            return PersistedState()
        }
    }
}
