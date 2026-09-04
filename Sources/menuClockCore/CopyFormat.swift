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

    public func text(for date: Date, timeZone: TimeZone) -> String {
        switch self {
        case .epoch: return ClockFormatter.epochString(date)
        case .iso: return ClockFormatter.iso8601String(date, timeZone: timeZone)
        case .short: return ClockFormatter.timeString(
            date, timeZone: timeZone, hourCycle: .h24, showSeconds: false)
        }
    }
}
