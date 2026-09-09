// SPDX-License-Identifier: GPL-2.0
import Foundation
import Observation

/// Single observable state holder. @MainActor by construction; the 1 Hz
/// timer uses target/selector (no @Sendable closure) and is added to
/// RunLoop.main in .common mode so the panel keeps ticking while open.
@MainActor
@Observable
public final class ClockStore: NSObject {
    public private(set) var cities: [CityClock]
    public private(set) var settings: DisplaySettings
    public private(set) var primaryCityID: UUID?
    public private(set) var now: Date

    private var timer: Timer?
    private var timeZoneObserver: NSObjectProtocol?
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let state = SettingsPersistence.load(from: defaults)
        // A per-section salvage decode can produce an empty list or a
        // primary that no longer exists; normalize both here.
        let cities = state.cities.isEmpty ? DefaultCities.make() : state.cities
        self.cities = cities
        self.settings = state.settings
        self.primaryCityID = state.primaryCityID.flatMap { id in
            cities.first { $0.id == id }?.id
        } ?? cities.first { $0.source == .zone(DefaultCities.primaryZoneIdentifier) }?.id
        ?? cities.first?.id
        self.now = Date()
        super.init()
    }

    // MARK: - Derived state

    public var primaryCity: CityClock? {
        cities.first { $0.id == primaryCityID } ?? cities.first
    }

    public var primaryTimeZone: TimeZone {
        primaryCity?.timeZone ?? .current
    }

    /// Menubar text; the SwiftUI host re-renders on every dependency change
    /// and Text diffing makes identical strings a no-op. Honors the primary
    /// city's manual DST toggle.
    public var statusLabel: String {
        ClockFormatter.statusLabel(
            settings,
            date: now,
            timeZone: primaryTimeZone,
            dstExtraSeconds: primaryCity?.extraSeconds ?? 0
        )
    }

    // MARK: - Clock

    public func startClock() {
        guard timer == nil else { return }
        now = Date()
        // First tick at the NEXT wall-second boundary (never one past it):
        // ceil(now) fires in <=1s and renders the current second's tail.
        let nextSecond = Date(
            timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.up)
        )
        let newTimer = Timer(
            fireAt: nextSecond,
            interval: 1.0,
            target: self,
            selector: #selector(tickFired),
            userInfo: nil,
            repeats: true
        )
        newTimer.tolerance = 0.1
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer

        // Foundation caches the system zone at first access; without this,
        // "Local" rows keep the old wall time after the Mac changes zone.
        if timeZoneObserver == nil {
            timeZoneObserver = NotificationCenter.default.addObserver(
                forName: NSNotification.Name.NSSystemTimeZoneDidChange,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    NSTimeZone.resetSystemTimeZone()
                    self?.now = Date()
                }
            }
        }
    }

    public func stopClock() {
        timer?.invalidate()
        timer = nil
        if let observer = timeZoneObserver {
            NotificationCenter.default.removeObserver(observer)
            timeZoneObserver = nil
        }
    }

    @objc private func tickFired() {
        now = Date()
    }

    /// Test hook: injects a fixed instant as if the timer had fired.
    public func tickForTesting(with date: Date) {
        now = date
    }

    /// Call on application termination (the Timer retains self until here).
    public func shutdown() {
        stopClock()
        save()
    }

    // MARK: - Mutations (each persists immediately)

    public func save() {
        SettingsPersistence.save(
            PersistedState(cities: cities, primaryCityID: primaryCityID, settings: settings),
            to: defaults
        )
    }

    public func addCity(_ city: CityClock) {
        cities.append(city)
        save()
    }

    public func removeCity(id: UUID) {
        // Never leave the list empty: there is no UI to recover from that.
        guard cities.count > 1, cities.contains(where: { $0.id == id }) else { return }
        cities.removeAll { $0.id == id }
        if primaryCityID == id {
            primaryCityID = defaultPrimaryID()
        }
        save()
    }

    public func moveCity(from offset: Int, to destination: Int) {
        guard cities.indices.contains(offset) else { return }
        let moving = cities.remove(at: offset)
        let insertIndex = destination > offset ? destination - 1 : destination
        let clamped = min(max(insertIndex, 0), cities.count)
        cities.insert(moving, at: clamped)
        save()
    }

    public func renameCity(id: UUID, to label: String) {
        if let index = cities.firstIndex(where: { $0.id == id }) {
            cities[index].label = label
            save()
        }
    }

    public func setManualDST(id: UUID, enabled: Bool) {
        if let index = cities.firstIndex(where: { $0.id == id }) {
            cities[index].manualDST = enabled
            save()
        }
    }

    /// Re-persists the list in live GMT-offset order (descending). The
    /// panel always renders the stored order, so this is the "back to the
    /// default order" action.
    public func sortCitiesByOffset() {
        cities = DefaultCities.sortedByOffset(cities, at: now)
        save()
    }

    /// Discards all edits and brings back the factory list and primary city.
    public func restoreDefaultCities() {
        cities = DefaultCities.make()
        primaryCityID = defaultPrimaryID()
        save()
    }

    public func setPrimaryCity(id: UUID?) {
        primaryCityID = id ?? defaultPrimaryID()
        save()
    }

    /// Applies a density preset as a snapshot of the per-element flags.
    public func applyDensity(_ density: Density) {
        settings.density = density
        settings.flags = DensityPreset.flags(for: density)
        save()
    }

    /// Escape hatch for settings UIs: mutate then persist.
    public func modifySettings(_ change: (inout DisplaySettings) -> Void) {
        change(&settings)
        save()
    }

    private func defaultPrimaryID() -> UUID? {
        cities.first { $0.source == .zone(DefaultCities.primaryZoneIdentifier) }?.id
            ?? cities.first?.id
    }
}
