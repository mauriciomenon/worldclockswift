// SPDX-License-Identifier: GPL-2.0
import Foundation

/// What a click on a row copies; also drives the context-menu entries.
public enum CopyFormat: String, Codable, Hashable, CaseIterable, Sendable {
    case epoch
    case iso
    case short

    public var titleKey: String {
        switch self {
        case .epoch: return "Copy epoch unix"
        case .iso: return "Copy ISO 8601"
        case .short: return "Copy HH:mm"
        }
    }

    public func text(for date: Date, timeZone: TimeZone, dstExtraSeconds: Int = 0) -> String {
        switch self {
        case .iso: return ClockFormatter.iso8601String(
            date, timeZone: timeZone, dstExtraSeconds: dstExtraSeconds)
        // Absolute instant: manual DST does not rewrite history.
        case .epoch: return ClockFormatter.epochString(date)
        // Wall-clock format: matches what the row displays.
        case .short: return ClockFormatter.timeString(
            date,
            timeZone: timeZone,
            hourCycle: .h24,
            showSeconds: false,
            dstExtraSeconds: dstExtraSeconds
        )
        }
    }
}
