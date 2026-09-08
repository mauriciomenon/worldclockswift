// SPDX-License-Identifier: GPL-2.0
import Foundation
import os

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
        case .local:
            return .current
        case .zone(let identifier):
            if let zone = TimeZone(identifier: identifier) {
                return zone
            }
            // tzdata pruning (America/Curitiba etc.): use the canonical host
            // zone that carries this clock before giving up.
            if let fallback = OnlineZoneSearchService.prunedZoneFallbacks[identifier],
               let zone = TimeZone(identifier: fallback) {
                return zone
            }
            // A world clock showing local time under the wrong label is the
            // worst possible silent failure: log it, but only once per
            // identifier (this computed property runs every render).
            ZoneSource.logUnknownIdentifier(identifier)
            return .current
        }
    }

    private static let missLogLock = NSLock()
    nonisolated(unsafe) private static var loggedMisses: Set<String> = []

    private static func logUnknownIdentifier(_ identifier: String) {
        missLogLock.lock()
        let isFirst = loggedMisses.insert(identifier).inserted
        missLogLock.unlock()
        if isFirst {
            Logger(subsystem: LogInfo.subsystem, category: "timezone").fault(
                "Unknown time zone identifier '\(identifier, privacy: .public)'; showing local time instead"
            )
        }
    }

    public var isLocal: Bool {
        if case .local = self { return true }
        return false
    }

    // Hand-rolled Codable for a clean blob: {"zone":"America/Sao_Paulo"}
    // or {"local":true} (the derived form nests payloads under _0).
    private enum CodingKeys: String, CodingKey {
        case local
        case zone
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let identifier = try container.decodeIfPresent(String.self, forKey: .zone) {
            self = .zone(identifier)
        } else if container.contains(.local) {
            self = .local
        } else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(
                    codingPath: container.codingPath,
                    debugDescription: "ZoneSource needs a zone identifier or the local flag"
                )
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .local: try container.encode(true, forKey: .local)
        case .zone(let identifier): try container.encode(identifier, forKey: .zone)
        }
    }
}

public struct CityClock: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var label: String
    public var source: ZoneSource
    public var emoji: String?
    /// User-controlled daylight saving: shifts this clock +1h regardless of
    /// what the zone database says. The user owns the consistency.
    public var manualDST: Bool

    public init(
        id: UUID = UUID(),
        label: String,
        source: ZoneSource,
        emoji: String? = nil,
        manualDST: Bool = false
    ) {
        self.id = id
        self.label = label
        self.source = source
        self.emoji = emoji
        self.manualDST = manualDST
    }

    public var timeZone: TimeZone { source.timeZone }

    /// Seconds to add on top of the zone when manual DST is checked.
    public var extraSeconds: Int { manualDST ? 3600 : 0 }
}

// Lenient decode so adding fields later never invalidates existing blobs.
extension CityClock {
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        label = try container.decodeIfPresent(String.self, forKey: .label) ?? ""
        source = try container.decodeIfPresent(ZoneSource.self, forKey: .source) ?? .local
        emoji = try container.decodeIfPresent(String.self, forKey: .emoji) ?? nil
        manualDST = try container.decodeIfPresent(Bool.self, forKey: .manualDST) ?? false
    }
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
    public var showAnalogClock: Bool

    public init(
        showSeconds: Bool = false,
        showDate: Bool = false,
        showGMTOffset: Bool = false,
        showRelativeDay: Bool = false,
        showEpoch: Bool = false,
        showSecondary24h: Bool = false,
        showAnalogClock: Bool = true
    ) {
        self.showSeconds = showSeconds
        self.showDate = showDate
        self.showGMTOffset = showGMTOffset
        self.showRelativeDay = showRelativeDay
        self.showEpoch = showEpoch
        self.showSecondary24h = showSecondary24h
        self.showAnalogClock = showAnalogClock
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

/// Where the GMT offset label sits on a panel row.
public enum GmtPosition: String, Codable, Hashable, Sendable {
    /// Next to the city name (the reference app layout, default).
    case underName
    /// Directly below the row's big time, only there.
    case underTime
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
    /// Panel row main time font size, clamped to 13...22 by the UI.
    public var rowFontSize: Int
    public var statusBackground: StatusBackground
    public var gradientFromHex: String
    public var gradientToHex: String
    /// What clicking a row copies.
    public var clickCopyFormat: CopyFormat
    /// Where the GMT offset label renders on panel rows.
    public var gmtPosition: GmtPosition

    public init(
        schemaVersion: Int = DisplaySettings.currentSchemaVersion,
        density: Density = .classic,
        flags: ElementFlags = .classic,
        hourCycle: HourCycle = .h24,
        dateComponent: DateComponent = .yearMonthDay,
        dateOrder: DateOrder = .iso,
        statusFontSize: Int = 13,
        rowFontSize: Int = 17,
        statusBackground: StatusBackground = .transparent,
        gradientFromHex: String = "#3B82F6",
        gradientToHex: String = "#6366F1",
        clickCopyFormat: CopyFormat = .iso,
        gmtPosition: GmtPosition = .underName
    ) {
        self.schemaVersion = schemaVersion
        self.density = density
        self.flags = flags
        self.hourCycle = hourCycle
        self.dateComponent = dateComponent
        self.dateOrder = dateOrder
        self.statusFontSize = statusFontSize
        self.rowFontSize = rowFontSize
        self.statusBackground = statusBackground
        self.gradientFromHex = gradientFromHex
        self.gradientToHex = gradientToHex
        self.clickCopyFormat = clickCopyFormat
        self.gmtPosition = gmtPosition
    }

    /// Defaults match "The Clock" feel: status label is plain HH:mm of the
    /// primary city (classic flags carry no date/epoch), rows show GMT and
    /// relative day.
    public static let standard = DisplaySettings()
}

// Lenient decode: fields added in future versions fall back to defaults
// instead of invalidating blobs persisted by older builds.
extension ElementFlags {
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        showSeconds = try container.decodeIfPresent(Bool.self, forKey: .showSeconds) ?? false
        showDate = try container.decodeIfPresent(Bool.self, forKey: .showDate) ?? false
        showGMTOffset = try container.decodeIfPresent(Bool.self, forKey: .showGMTOffset) ?? false
        showRelativeDay = try container.decodeIfPresent(Bool.self, forKey: .showRelativeDay) ?? false
        showEpoch = try container.decodeIfPresent(Bool.self, forKey: .showEpoch) ?? false
        showSecondary24h = try container.decodeIfPresent(Bool.self, forKey: .showSecondary24h) ?? false
        showAnalogClock = try container.decodeIfPresent(Bool.self, forKey: .showAnalogClock) ?? true
    }
}

extension DisplaySettings {
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        // try? gives per-field isolation: one unknown enum rawValue in a
        // foreign/future blob degrades that field alone, not the section.
        schemaVersion = (try? container.decodeIfPresent(Int.self, forKey: .schemaVersion))
            ?? Self.currentSchemaVersion
        density = (try? container.decodeIfPresent(Density.self, forKey: .density)) ?? .classic
        flags = (try? container.decodeIfPresent(ElementFlags.self, forKey: .flags)) ?? .classic
        hourCycle = (try? container.decodeIfPresent(HourCycle.self, forKey: .hourCycle)) ?? .h24
        dateComponent = (try? container.decodeIfPresent(DateComponent.self, forKey: .dateComponent))
            ?? .yearMonthDay
        dateOrder = (try? container.decodeIfPresent(DateOrder.self, forKey: .dateOrder)) ?? .iso
        statusFontSize = (try? container.decodeIfPresent(Int.self, forKey: .statusFontSize)) ?? 13
        rowFontSize = (try? container.decodeIfPresent(Int.self, forKey: .rowFontSize)) ?? 17
        statusBackground = (try? container.decodeIfPresent(
            StatusBackground.self, forKey: .statusBackground)) ?? .transparent
        gradientFromHex = (try? container.decodeIfPresent(String.self, forKey: .gradientFromHex))
            ?? "#3B82F6"
        gradientToHex = (try? container.decodeIfPresent(String.self, forKey: .gradientToHex))
            ?? "#6366F1"
        clickCopyFormat = (try? container.decodeIfPresent(CopyFormat.self, forKey: .clickCopyFormat))
            ?? .iso
        gmtPosition = (try? container.decodeIfPresent(GmtPosition.self, forKey: .gmtPosition))
            ?? .underName
    }
}

public enum DefaultCities {
    /// The menubar shows this zone's clock by default (user request).
    public static let primaryZoneIdentifier = "America/Sao_Paulo"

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

    /// Stable sort by live effective GMT offset at `date` (zone offset plus
    /// manual DST, the same number the GMT label renders), descending.
    public static func sortedByOffset(_ cities: [CityClock], at date: Date = Date()) -> [CityClock] {
        cities.sorted { a, b in
            let offsetA = a.timeZone.secondsFromGMT(for: date) + a.extraSeconds
            let offsetB = b.timeZone.secondsFromGMT(for: date) + b.extraSeconds
            if offsetA != offsetB { return offsetA > offsetB }
            return a.label < b.label
        }
    }
}
