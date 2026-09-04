import Foundation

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

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion)
            ?? DisplaySettings.currentSchemaVersion
        cities = try container.decodeIfPresent([CityClock].self, forKey: .cities)
            ?? DefaultCities.make()
        primaryCityID = try container.decodeIfPresent(UUID.self, forKey: .primaryCityID)
        settings = try container.decodeIfPresent(DisplaySettings.self, forKey: .settings)
            ?? .standard
    }
}

public enum SettingsPersistence {
    /// Bump the "v1" suffix when PersistedState changes incompatibly.
    public static let defaultsKey = "menuClock.settings.v1"
    public static let corruptKey = defaultsKey + ".corrupt"

    public static func save(_ state: PersistedState, to defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: defaultsKey)
    }

    /// Never throws: unreadable data is preserved under `corruptKey` for
    /// recovery and defaults are returned.
    public static func load(from defaults: UserDefaults) -> PersistedState {
        guard let data = defaults.data(forKey: defaultsKey) else {
            return PersistedState()
        }
        do {
            return try JSONDecoder().decode(PersistedState.self, from: data)
        } catch {
            defaults.set(data, forKey: corruptKey)
            return PersistedState()
        }
    }
}
