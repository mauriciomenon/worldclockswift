import Foundation

/// Where a clock row takes its time zone from. The identifier is stored
/// (not TimeZone itself) so the persisted blob stays portable and the
/// decode stays tolerant to unknown identifiers.
public enum ZoneSource: Codable, Hashable, Sendable {
    /// The system's current time zone, always live.
    case local
    /// An IANA time zone identifier, e.g. "America/Sao_Paulo".
    case zone(String)

    public var timeZone: TimeZone {
        switch self {
        case .local: return .current
        case .zone(let identifier): return TimeZone(identifier: identifier) ?? .current
        }
    }

    public var isLocal: Bool {
        if case .local = self { return true }
        return false
    }
}

public struct CityClock: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var label: String
    public var source: ZoneSource
    public var emoji: String?

    public init(id: UUID = UUID(), label: String, source: ZoneSource, emoji: String? = nil) {
        self.id = id
        self.label = label
        self.source = source
        self.emoji = emoji
    }

    public var timeZone: TimeZone { source.timeZone }
}

public enum Density: String, Codable, Hashable, Sendable {
    case tldr
    case classic
    case decorated
}

/// Single source of truth for what is rendered. Density presets are only
/// named snapshots that write this struct; toggling a checkbox leaves the
/// snapshot behind (the UI shows "custom").
public struct ElementFlags: Codable, Hashable, Sendable {
    public var showSeconds: Bool
    public var showDate: Bool
    public var showGMTOffset: Bool
    public var showRelativeDay: Bool
    public var showEpoch: Bool
    public var showSecondary24h: Bool

    public init(
        showSeconds: Bool = false,
        showDate: Bool = false,
        showGMTOffset: Bool = false,
        showRelativeDay: Bool = false,
        showEpoch: Bool = false,
        showSecondary24h: Bool = false
    ) {
        self.showSeconds = showSeconds
        self.showDate = showDate
        self.showGMTOffset = showGMTOffset
        self.showRelativeDay = showRelativeDay
        self.showEpoch = showEpoch
        self.showSecondary24h = showSecondary24h
    }

    public static let tldr = ElementFlags()
    public static let classic = ElementFlags(showGMTOffset: true, showRelativeDay: true)
    public static let decorated = ElementFlags(
        showDate: true,
        showGMTOffset: true,
        showRelativeDay: true,
        showEpoch: true,
        showSecondary24h: true
    )
}

public enum DensityPreset {
    public static func flags(for density: Density) -> ElementFlags {
        switch density {
        case .tldr: return .tldr
        case .classic: return .classic
        case .decorated: return .decorated
        }
    }
}

public enum HourCycle: String, Codable, Hashable, Sendable {
    case h12
    case h24
}

public enum DateComponent: String, Codable, Hashable, Sendable {
    case none
    case day
    case monthDay
    case yearMonthDay
}

public enum DateOrder: String, Codable, Hashable, Sendable {
    case iso          // yyyy-MM-dd
    case usa          // MM/dd/yyyy
    case europeBrazil // dd/MM/yyyy
}

public enum StatusBackground: Codable, Hashable, Sendable {
    case transparent
    case gradientPreset(GradientPreset)
    case gradientCustom
}

public enum GradientPreset: String, Codable, Hashable, Sendable {
    case blueIndigo
    case orangePink
    case greenTeal
}

public struct DisplaySettings: Codable, Hashable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var density: Density
    public var flags: ElementFlags
    public var hourCycle: HourCycle
    public var dateComponent: DateComponent
    public var dateOrder: DateOrder
    /// Status item font size, clamped to 11...22 by the UI.
    public var statusFontSize: Int
    public var statusBackground: StatusBackground
    public var gradientFromHex: String
    public var gradientToHex: String

    public init(
        schemaVersion: Int = DisplaySettings.currentSchemaVersion,
        density: Density = .classic,
        flags: ElementFlags = .classic,
        hourCycle: HourCycle = .h24,
        dateComponent: DateComponent = .yearMonthDay,
        dateOrder: DateOrder = .iso,
        statusFontSize: Int = 13,
        statusBackground: StatusBackground = .transparent,
        gradientFromHex: String = "#3B82F6",
        gradientToHex: String = "#6366F1"
    ) {
        self.schemaVersion = schemaVersion
        self.density = density
        self.flags = flags
        self.hourCycle = hourCycle
        self.dateComponent = dateComponent
        self.dateOrder = dateOrder
        self.statusFontSize = statusFontSize
        self.statusBackground = statusBackground
        self.gradientFromHex = gradientFromHex
        self.gradientToHex = gradientToHex
    }

    /// Defaults match "The Clock" feel: status label is plain HH:mm of the
    /// primary city (classic flags carry no date/epoch), rows show GMT and
    /// relative day.
    public static let standard = DisplaySettings()
}

public enum DefaultCities {
    /// Initial list, ordered by descending GMT offset (northern/western
    /// spread), mirroring the reference app. Offsets shown at runtime are
    /// always computed live, never taken from this order.
    public static func make() -> [CityClock] {
        [
            CityClock(label: "Pequim", source: .zone("Asia/Shanghai")),
            CityClock(label: "Berlin", source: .zone("Europe/Berlin")),
            CityClock(label: "Sao Paulo", source: .zone("America/Sao_Paulo")),
            CityClock(label: "Buenos Aires", source: .zone("America/Argentina/Buenos_Aires")),
            CityClock(label: "Assuncao", source: .zone("America/Asuncion")),
            CityClock(label: "Nova York", source: .zone("America/New_York")),
            CityClock(label: "Houston", source: .zone("America/Chicago")),
            CityClock(label: "San Francisco", source: .zone("America/Los_Angeles")),
        ]
    }

    /// Stable sort by live GMT offset at `date`, descending (biggest offset first).
    public static func sortedByOffset(_ cities: [CityClock], at date: Date = Date()) -> [CityClock] {
        cities.sorted { a, b in
            let offsetA = a.timeZone.secondsFromGMT(for: date)
            let offsetB = b.timeZone.secondsFromGMT(for: date)
            if offsetA != offsetB { return offsetA > offsetB }
            return a.label < b.label
        }
    }
}
