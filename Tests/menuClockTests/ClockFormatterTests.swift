// SPDX-License-Identifier: GPL-2.0
import Foundation
import Testing
@testable import menuClockCore

// MARK: - Fixtures

/// Builds a Date from wall-clock components in a fixed zone.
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
private let sp = "America/Sao_Paulo"
private let shanghai = "Asia/Shanghai"
private let berlin = "Europe/Berlin"
private let newYork = "America/New_York"
private let losAngeles = "America/Los_Angeles"
private let kolkata = "Asia/Kolkata"
private let kathmandu = "Asia/Kathmandu"
private let auckland = "Pacific/Auckland"

/// 2026-09-04 14:32:05 UTC == 11:32:05 in Sao Paulo (GMT-3) == 22:32:05 in
/// Pequim (GMT+8). All tests pin zones explicitly; output is en_US_POSIX.
private let fixture = date(2026, 9, 4, 14, 32, 5, in: utc)

// MARK: - Time

struct TimeFormattingTests {
    @Test func time24hNoSeconds() {
        #expect(ClockFormatter.timeString(fixture, timeZone: TimeZone(identifier: sp)!, hourCycle: .h24, showSeconds: false) == "11:32")
    }

    @Test func time24hSeconds() {
        #expect(ClockFormatter.timeString(fixture, timeZone: TimeZone(identifier: sp)!, hourCycle: .h24, showSeconds: true) == "11:32:05")
    }

    @Test func time12hMorning() {
        #expect(ClockFormatter.timeString(fixture, timeZone: TimeZone(identifier: sp)!, hourCycle: .h12, showSeconds: false) == "11:32 AM")
    }

    @Test func time12hSeconds() {
        #expect(ClockFormatter.timeString(fixture, timeZone: TimeZone(identifier: sp)!, hourCycle: .h12, showSeconds: true) == "11:32:05 AM")
    }

    @Test func time12hAfternoon() {
        let noonSP = date(2026, 9, 4, 15, 32, 5, in: utc) // 12:32:05 in SP
        #expect(ClockFormatter.timeString(noonSP, timeZone: TimeZone(identifier: sp)!, hourCycle: .h12, showSeconds: false) == "12:32 PM")
    }

    @Test func time12hMidnight() {
        let midnightSP = date(2026, 9, 4, 3, 32, 0, in: utc) // 00:32 in SP
        #expect(ClockFormatter.timeString(midnightSP, timeZone: TimeZone(identifier: sp)!, hourCycle: .h12, showSeconds: false) == "12:32 AM")
    }

    @Test func secondary24h() {
        #expect(ClockFormatter.secondary24hString(fixture, timeZone: TimeZone(identifier: shanghai)!) == "22:32")
    }

    @Test func manualDSTAtSpringForwardUsesFixedOffset() {
        // Codex trace: NY, 2026-03-08T06:30Z (base 01:30 EST). A manual +1h
        // must read 02:30, not 03:30 (the date-shift implementation jumped
        // two hours because the zone offset changed inside the window).
        let springForward = date(2026, 3, 8, 6, 30, in: utc)
        #expect(ClockFormatter.timeString(
            springForward, timeZone: TimeZone(identifier: newYork)!,
            hourCycle: .h24, showSeconds: false, dstExtraSeconds: 3600
        ) == "02:30")
        // Wall clock and GMT label move together (base -5 + 1h = -4).
        #expect(ClockFormatter.gmtOffsetString(
            TimeZone(identifier: newYork)!, at: springForward, extraSeconds: 3600
        ) == "GMT-4")
    }

    @Test func manualDSTAtFallBackUsesFixedOffset() {
        // Codex trace: NY, 2026-11-01T05:30Z (base 01:30 EDT). A manual +1h
        // must read 02:30, not vanish back to 01:30.
        let fallBack = date(2026, 11, 1, 5, 30, in: utc)
        #expect(ClockFormatter.timeString(
            fallBack, timeZone: TimeZone(identifier: newYork)!,
            hourCycle: .h24, showSeconds: false, dstExtraSeconds: 3600
        ) == "02:30")
    }

    @Test func manualDSTShiftsTimeAndOffset() {
        let zone = TimeZone(identifier: sp)!
        // Sao Paulo 11:32 with the manual DST toggle on reads 12:32, GMT-2.
        #expect(ClockFormatter.timeString(fixture, timeZone: zone, hourCycle: .h24, showSeconds: false, dstExtraSeconds: 3600) == "12:32")
        #expect(ClockFormatter.gmtOffsetString(zone, at: fixture, extraSeconds: 3600) == "GMT-2")
        // Epoch stays absolute even with manual DST on.
        #expect(ClockFormatter.epochString(fixture) == "1788532325")
    }

    @Test func manualDSTCanFlipRelativeDay() {
        // 23:30 local + 1h manual DST crosses into Sep 4; the reference day
        // is Sep 3, so the clock reads one day ahead.
        let lateEvening = date(2026, 9, 4, 2, 30, in: utc) // 23:30 Sep 3 in SP
        let reference = date(2026, 9, 3, 22, 0, in: utc)   // Sep 3 in UTC
        let offset = ClockFormatter.dayOffset(
            from: lateEvening, in: TimeZone(identifier: sp)!,
            to: reference, in: TimeZone(identifier: utc)!,
            fromExtraSeconds: 3600
        )
        #expect(offset == 1)
    }

    @Test func primaryManualDSTKeepsPrimaryRowToday() {
        // Same instant, same zone, primary has manual DST on: the primary
        // row's label must agree with itself (Today, not Tomorrow).
        let offset = ClockFormatter.dayOffset(
            from: fixture, in: TimeZone(identifier: sp)!,
            to: fixture, in: TimeZone(identifier: sp)!,
            fromExtraSeconds: 3600,
            toExtraSeconds: 3600
        )
        #expect(offset == 0)
    }

    @Test func primaryManualDSTDifferencesAreTruthful() {
        // SP primary with manual DST (displaying Sep 4 00:30), Buenos Aires
        // row without (displaying Sep 3 23:30) -> Yesterday.
        let instant = date(2026, 9, 4, 2, 30, in: utc)
        let offset = ClockFormatter.dayOffset(
            from: instant, in: TimeZone(identifier: "America/Argentina/Buenos_Aires")!,
            to: instant, in: TimeZone(identifier: sp)!,
            fromExtraSeconds: 0,
            toExtraSeconds: 3600
        )
        #expect(offset == -1)
    }
}

// MARK: - Date components and orders

struct DateFormattingTests {
    private let zone = TimeZone(identifier: sp)!

    @Test func dayOnly() {
        #expect(ClockFormatter.dateString(fixture, timeZone: zone, component: .day, order: .iso) == "04")
    }

    @Test func monthDayISO() {
        #expect(ClockFormatter.dateString(fixture, timeZone: zone, component: .monthDay, order: .iso) == "09-04")
    }

    @Test func monthDayUSA() {
        #expect(ClockFormatter.dateString(fixture, timeZone: zone, component: .monthDay, order: .usa) == "09/04")
    }

    @Test func monthDayEuropeBrazil() {
        #expect(ClockFormatter.dateString(fixture, timeZone: zone, component: .monthDay, order: .europeBrazil) == "04/09")
    }

    @Test func yearMonthDayISO() {
        #expect(ClockFormatter.dateString(fixture, timeZone: zone, component: .yearMonthDay, order: .iso) == "2026-09-04")
    }

    @Test func yearMonthDayUSA() {
        #expect(ClockFormatter.dateString(fixture, timeZone: zone, component: .yearMonthDay, order: .usa) == "09/04/2026")
    }

    @Test func yearMonthDayEuropeBrazil() {
        #expect(ClockFormatter.dateString(fixture, timeZone: zone, component: .yearMonthDay, order: .europeBrazil) == "04/09/2026")
    }

    @Test func noneIsEmpty() {
        #expect(ClockFormatter.dateString(fixture, timeZone: zone, component: .none, order: .iso) == "")
    }
}

// MARK: - GMT offsets (live, DST aware)

struct GMTOffsetTests {
    @Test func saoPauloNegative() {
        #expect(ClockFormatter.gmtOffsetString(TimeZone(identifier: sp)!, at: fixture) == "GMT-3")
    }

    @Test func shanghaiPositive() {
        #expect(ClockFormatter.gmtOffsetString(TimeZone(identifier: shanghai)!, at: fixture) == "GMT+8")
    }

    @Test func kolkataHalfHour() {
        #expect(ClockFormatter.gmtOffsetString(TimeZone(identifier: kolkata)!, at: fixture) == "GMT+5:30")
    }

    @Test func kathmanduQuarterHour() {
        #expect(ClockFormatter.gmtOffsetString(TimeZone(identifier: kathmandu)!, at: fixture) == "GMT+5:45")
    }

    @Test func newYorkBeforeSpringForward() {
        let instant = date(2026, 3, 8, 6, 59, in: utc) // still EST
        #expect(ClockFormatter.gmtOffsetString(TimeZone(identifier: newYork)!, at: instant) == "GMT-5")
    }

    @Test func newYorkAfterSpringForward() {
        let instant = date(2026, 3, 8, 7, 1, in: utc) // already EDT
        #expect(ClockFormatter.gmtOffsetString(TimeZone(identifier: newYork)!, at: instant) == "GMT-4")
    }

    @Test func berlinBeforeSpringForward() {
        let instant = date(2026, 3, 29, 0, 59, in: utc) // still CET
        #expect(ClockFormatter.gmtOffsetString(TimeZone(identifier: berlin)!, at: instant) == "GMT+1")
    }

    @Test func berlinAfterSpringForward() {
        let instant = date(2026, 3, 29, 1, 1, in: utc) // already CEST
        #expect(ClockFormatter.gmtOffsetString(TimeZone(identifier: berlin)!, at: instant) == "GMT+2")
    }

    @Test func berlinOffsetIsLiveNotStored() {
        let winter = date(2026, 1, 15, 12, in: utc)
        #expect(ClockFormatter.gmtOffsetString(TimeZone(identifier: berlin)!, at: winter) == "GMT+1")
        #expect(ClockFormatter.gmtOffsetString(TimeZone(identifier: berlin)!, at: fixture) == "GMT+2")
    }
}

// MARK: - Relative day (vs primary city calendar day)

struct DayOffsetTests {
    @Test func sameDayAcrossDateLine() {
        // 22:32 Sep 4 in Pequim is 11:32 Sep 4 in Sao Paulo.
        let offset = ClockFormatter.dayOffset(
            from: fixture, in: TimeZone(identifier: shanghai)!,
            to: fixture, in: TimeZone(identifier: sp)!
        )
        #expect(offset == 0)
    }

    @Test func tomorrowAcrossYearBoundary() {
        // Same instant: Jan 1 03:00 in Auckland vs Dec 31 11:00 in Sao Paulo.
        let instant = date(2026, 12, 31, 14, 0, in: utc)
        let offset = ClockFormatter.dayOffset(
            from: instant, in: TimeZone(identifier: auckland)!,
            to: instant, in: TimeZone(identifier: sp)!
        )
        #expect(offset == 1)
    }

    @Test func yesterday() {
        // Same instant: Sep 4 20:30 in LA vs Sep 5 00:30 in Sao Paulo.
        let instant = date(2026, 9, 5, 3, 30, in: utc)
        let offset = ClockFormatter.dayOffset(
            from: instant, in: TimeZone(identifier: losAngeles)!,
            to: instant, in: TimeZone(identifier: sp)!
        )
        #expect(offset == -1)
    }
}

// MARK: - Machine formats

struct MachineFormatTests {
    @Test func epoch() {
        #expect(ClockFormatter.epochString(fixture) == "1788532325")
    }

    @Test func iso8601WithOffset() {
        #expect(ClockFormatter.iso8601String(fixture, timeZone: TimeZone(identifier: sp)!) == "2026-09-04T11:32:05-03:00")
    }
}

// MARK: - Status label goldens

struct StatusLabelTests {
    private let zone = TimeZone(identifier: sp)!

    @Test func classicIsTimeOnly() {
        #expect(ClockFormatter.statusLabel(.standard, date: fixture, timeZone: zone) == "11:32")
    }

    @Test func decoratedIgnoresEpochOnBar() {
        // The Unix epoch is panel-only by design: the menubar label must
        // never include it, even with the flag on.
        var settings = DisplaySettings(density: .decorated, flags: .decorated)
        settings.flags.showSeconds = true
        #expect(ClockFormatter.statusLabel(settings, date: fixture, timeZone: zone) == "2026-09-04 11:32:05")
    }

    @Test func decoratedWithUSAOrder() {
        var settings = DisplaySettings(density: .decorated, flags: .decorated)
        settings.flags.showSeconds = true
        settings.dateOrder = .usa
        #expect(ClockFormatter.statusLabel(settings, date: fixture, timeZone: zone) == "09/04/2026 11:32:05")
    }

    @Test func dateUSAOrder() {
        var settings = DisplaySettings()
        settings.flags = ElementFlags(showDate: true)
        settings.dateComponent = .yearMonthDay
        settings.dateOrder = .usa
        #expect(ClockFormatter.statusLabel(settings, date: fixture, timeZone: zone) == "09/04/2026 11:32")
    }

    @Test func dateEuropeBrazilMonthDay() {
        var settings = DisplaySettings()
        settings.flags = ElementFlags(showDate: true)
        settings.dateComponent = .monthDay
        settings.dateOrder = .europeBrazil
        #expect(ClockFormatter.statusLabel(settings, date: fixture, timeZone: zone) == "04/09 11:32")
    }

    @Test func twelveHourCycle() {
        var settings = DisplaySettings()
        settings.hourCycle = .h12
        #expect(ClockFormatter.statusLabel(settings, date: fixture, timeZone: zone) == "11:32 AM")
    }

    @Test func showDateWithoutComponentSkipsDate() {
        var settings = DisplaySettings()
        settings.flags = ElementFlags(showDate: true)
        settings.dateComponent = .none
        #expect(ClockFormatter.statusLabel(settings, date: fixture, timeZone: zone) == "11:32")
    }
}

// MARK: - Default cities ordering

struct DefaultCitiesTests {
    @Test func sortedByLiveOffsetDescending() {
        let sorted = DefaultCities.sortedByOffset(DefaultCities.make(), at: fixture)
        #expect(sorted.first?.label == "Pequim")
        #expect(sorted.last?.label == "San Francisco")
    }

    @Test func listContainsEightCities() {
        #expect(DefaultCities.make().count == 8)
    }
}

// MARK: - Zone source and persistence basics

struct ModelTests {
    @Test func localSourceResolvesToCurrent() {
        #expect(ZoneSource.local.timeZone == .current)
    }

    @Test func knownZoneResolves() {
        #expect(ZoneSource.zone(kathmandu).timeZone.identifier == kathmandu)
    }

    @Test func unknownZoneFallsBackToCurrent() {
        #expect(ZoneSource.zone("Nowhere/Nowhere").timeZone == .current)
    }

    @Test func settingsRoundTrip() throws {
        var settings = DisplaySettings.standard
        settings.flags = .decorated
        settings.statusFontSize = 18
        settings.statusBackground = .gradientPreset(.orangePink)

        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(DisplaySettings.self, from: data)
        #expect(decoded == settings)
    }

    @Test func corruptBlobThrowsInsteadOfCrashing() {
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(DisplaySettings.self, from: Data("garbage".utf8))
        }
    }

    @Test func densityPresetsSnapFlags() {
        #expect(DensityPreset.flags(for: .tldr) == ElementFlags())
        #expect(DensityPreset.flags(for: .classic).showGMTOffset)
        #expect(DensityPreset.flags(for: .decorated).showEpoch)
    }

    @Test func analogClockDefaultsOnAndSurvivesLenientDecode() throws {
        #expect(ElementFlags().showAnalogClock)
        let flags = try JSONDecoder().decode(ElementFlags.self, from: Data("{}".utf8))
        #expect(flags.showAnalogClock)
        let explicitOff = #"{"showAnalogClock":false}"#
        let off = try JSONDecoder().decode(ElementFlags.self, from: Data(explicitOff.utf8))
        #expect(!off.showAnalogClock)
    }

    @Test func newSettingsDefaultAndSurviveLenientDecode() throws {
        let settings = try JSONDecoder().decode(DisplaySettings.self, from: Data("{}".utf8))
        #expect(settings.clickCopyFormat == .iso)
        #expect(settings.gmtPosition == .underName)

        let json = #"{"clickCopyFormat":"epoch","gmtPosition":"underTime"}"#
        let decoded = try JSONDecoder().decode(DisplaySettings.self, from: Data(json.utf8))
        #expect(decoded.clickCopyFormat == .epoch)
        #expect(decoded.gmtPosition == .underTime)
    }
}
