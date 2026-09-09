// SPDX-License-Identifier: GPL-2.0
import Foundation

/// Pure date/time formatting. Every function takes explicit TimeZone (and
/// produces en_US_POSIX output), so results are deterministic regardless of
/// the machine's locale — this is what the test matrix pins down.
///
/// Formatters are created per call on purpose: the hot path renders at 1 Hz
/// and the caller skips work when the rendered string is unchanged.
public enum ClockFormatter {
    private static let posix = Locale(identifier: "en_US_POSIX")

    // MARK: - Time

    /// "HH:mm", "HH:mm:ss", "h:mm AM" or "h:mm:ss AM" depending on settings.
    /// `dstExtraSeconds` implements the manual DST toggle: the wall clock is
    /// rendered in a fixed offset of (zone + extra), so a manual +1h is
    /// exactly +1h even across the zone's own DST transitions.
    public static func timeString(
        _ date: Date,
        timeZone: TimeZone,
        hourCycle: HourCycle,
        showSeconds: Bool,
        dstExtraSeconds: Int = 0
    ) -> String {
        let format: String
        switch (hourCycle, showSeconds) {
        case (.h24, false): format = "HH:mm"
        case (.h24, true): format = "HH:mm:ss"
        case (.h12, false): format = "h:mm a"
        case (.h12, true): format = "h:mm:ss a"
        }
        return string(
            date,
            timeZone: effectiveZone(timeZone, at: date, extraSeconds: dstExtraSeconds),
            format: format
        )
    }

    /// The secondary 24h readout shown on decorated rows.
    public static func secondary24hString(
        _ date: Date,
        timeZone: TimeZone,
        dstExtraSeconds: Int = 0
    ) -> String {
        string(
            date,
            timeZone: effectiveZone(timeZone, at: date, extraSeconds: dstExtraSeconds),
            format: "HH:mm"
        )
    }

    // MARK: - Date

    /// Date portion per selected components and order. Empty for .none.
    public static func dateString(
        _ date: Date,
        timeZone: TimeZone,
        component: DateComponent,
        order: DateOrder,
        dstExtraSeconds: Int = 0
    ) -> String {
        let zone = effectiveZone(timeZone, at: date, extraSeconds: dstExtraSeconds)
        let separator = order == .iso ? "-" : "/"
        switch component {
        case .none:
            return ""
        case .day:
            return string(date, timeZone: zone, format: "dd")
        case .monthDay:
            // ISO and US lead with the month; EU/BR leads with the day.
            let format = order == .europeBrazil ? "dd\(separator)MM" : "MM\(separator)dd"
            return string(date, timeZone: zone, format: format)
        case .yearMonthDay:
            let format: String
            switch order {
            case .iso: format = "yyyy\(separator)MM\(separator)dd"
            case .usa: format = "MM\(separator)dd\(separator)yyyy"
            case .europeBrazil: format = "dd\(separator)MM\(separator)yyyy"
            }
            return string(date, timeZone: zone, format: format)
        }
    }

    // MARK: - Offsets and relative day

    /// Live GMT offset, e.g. "GMT-3", "GMT+1", "GMT+5:30", "GMT+5:45".
    /// Computed from the time zone at `date` so DST is always current; the
    /// manual DST toggle adds its hour on top.
    public static func gmtOffsetString(
        _ timeZone: TimeZone,
        at date: Date,
        extraSeconds: Int = 0
    ) -> String {
        let totalMinutes = (timeZone.secondsFromGMT(for: date) + extraSeconds) / 60
        let sign = totalMinutes < 0 ? "-" : "+"
        let hours = abs(totalMinutes) / 60
        let minutes = abs(totalMinutes) % 60
        if minutes == 0 {
            return "GMT\(sign)\(hours)"
        }
        return "GMT\(sign)\(hours):\(String(format: "%02d", minutes))"
    }

    /// Whole-day offset of `date` (in `zone`) relative to `reference`
    /// (in `referenceZone`). 0 = same calendar day, -1 = yesterday,
    /// 1 = tomorrow from the reference's point of view. Both sides honor
    /// their manual DST shifts so the label always agrees with the dates
    /// actually displayed.
    public static func dayOffset(
        from date: Date,
        in zone: TimeZone,
        to reference: Date,
        in referenceZone: TimeZone,
        fromExtraSeconds: Int = 0,
        toExtraSeconds: Int = 0
    ) -> Int {
        dayNumber(date, in: zone, extraSeconds: fromExtraSeconds)
            - dayNumber(reference, in: referenceZone, extraSeconds: toExtraSeconds)
    }

    /// Local calendar-day number: wall-clock seconds since the epoch
    /// floored to whole days. The manual DST extra joins the zone's own
    /// offset (fixed-offset semantics, same as the rendered GMT label).
    private static func dayNumber(_ date: Date, in zone: TimeZone, extraSeconds: Int = 0) -> Int {
        let localSeconds = date.timeIntervalSince1970
            + Double(zone.secondsFromGMT(for: date) + extraSeconds)
        return Int(floor(localSeconds / 86400.0))
    }

    // MARK: - Machine formats

    public static func epochString(_ date: Date) -> String {
        String(Int(date.timeIntervalSince1970))
    }

    /// ISO 8601 with the effective numeric offset (zone + manual DST), so
    /// the pasted wall time matches what the row displays.
    public static func iso8601String(
        _ date: Date,
        timeZone: TimeZone,
        dstExtraSeconds: Int = 0
    ) -> String {
        string(
            date,
            timeZone: effectiveZone(timeZone, at: date, extraSeconds: dstExtraSeconds),
            format: "yyyy-MM-dd'T'HH:mm:ssXXX"
        )
    }

    // MARK: - Status label

    /// Menubar label: date and time only (the Unix epoch is a panel-row
    /// detail and must never widen the menubar). Manual DST shifts the wall
    /// clock; with classic flags this is just "HH:mm" (or with seconds).
    public static func statusLabel(
        _ settings: DisplaySettings,
        date: Date,
        timeZone: TimeZone,
        dstExtraSeconds: Int = 0
    ) -> String {
        var parts: [String] = []
        if settings.flags.showDate, settings.dateComponent != .none {
            parts.append(dateString(
                date,
                timeZone: timeZone,
                component: settings.dateComponent,
                order: settings.dateOrder,
                dstExtraSeconds: dstExtraSeconds
            ))
        }
        parts.append(timeString(
            date,
            timeZone: timeZone,
            hourCycle: settings.hourCycle,
            showSeconds: settings.flags.showSeconds,
            dstExtraSeconds: dstExtraSeconds
        ))
        return parts.joined(separator: " ")
    }

    // MARK: - Private

    /// A copy of `zone` pinned to its offset at `date` plus the manual DST
    /// shift. Fixed-offset semantics: a manual +1h is exactly +1h on the
    /// wall clock and moves in lockstep with the GMT label, immune to the
    /// zone's own transitions inside the shifted window.
    private static func effectiveZone(
        _ zone: TimeZone, at date: Date, extraSeconds: Int
    ) -> TimeZone {
        guard extraSeconds != 0 else { return zone }
        return TimeZone(secondsFromGMT: zone.secondsFromGMT(for: date) + extraSeconds) ?? zone
    }

    private static func string(_ date: Date, timeZone: TimeZone, format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = posix
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
}
