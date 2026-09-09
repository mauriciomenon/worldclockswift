// SPDX-License-Identifier: GPL-2.0
import SwiftUI
import menuClockCore

/// Settings window content: Cities (list management) and Display (formats,
/// menubar styling, rows and information density).
struct SettingsView: View {
    let store: ClockStore

    @State private var newZone: String = ""
    @State private var zoneQuery: String = ""
    @State private var selectedLabel: String?
    @State private var showRestoreConfirmation = false
    @State private var onlineHits: [GeoSearchHit] = []

    private static let localSentinel = "__local__"
    /// Picker-only row: shows "Select" as an instruction, never a choice.
    private static let selectSentinel = ""

    var body: some View {
        TabView {
            citiesTab
                .tabItem { L10n.text("Cities") }
            displayTab
                .tabItem { L10n.text("Display") }
        }
        .frame(width: 600, height: 500)
    }

    // MARK: - Cities tab

    private var citiesTab: some View {
        // Deliberately not a Form: macOS grouped Forms auto-size and center
        // descendant text fields, which fights the fixed columns below.
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            ZStack(alignment: .leading) {
                                if zoneQuery.isEmpty {
                                    L10n.text("Search")
                                        .foregroundStyle(.tertiary)
                                        .allowsHitTesting(false)
                                }
                                TextField(text: Binding(
                                    get: { zoneQuery },
                                    set: { newValue in
                                        // A hand-edited query invalidates the
                                        // staged selection: Add must never add
                                        // a city that is not what is on screen.
                                        // (selectZone writes state directly and
                                        // does not run this setter.)
                                        let changed = newValue != zoneQuery
                                        zoneQuery = newValue
                                        guard changed else { return }
                                        let staged = newZone.isEmpty
                                            ? nil
                                            : (selectedLabel ?? Self.zoneDisplayName(newZone))
                                        if newValue != staged {
                                            newZone = ""
                                            selectedLabel = nil
                                        }
                                    }
                                )) {
                                    EmptyView()
                                }
                                .textFieldStyle(.plain)
                                .multilineTextAlignment(.leading)
                            }
                            .roundedField()
                            .frame(maxWidth: .infinity)

                            Picker("", selection: zonePickerBinding) {
                                Text(L10n.string("Select"))
                                    .tag(Self.selectSentinel)
                                    .foregroundStyle(.secondary)
                                    .disabled(true)
                                Text(pickerLabel(Self.localSentinel)).tag(Self.localSentinel)
                                ForEach(TimeZone.knownTimeZoneIdentifiers.sorted(), id: \.self) { identifier in
                                    Text(pickerLabel(identifier)).tag(identifier)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 200)

                            Button(L10n.string("Add")) { addSelected() }
                                .disabled(newZone.isEmpty)
                        }

                        if !offlineSuggestions.isEmpty || !onlineHits.isEmpty {
                            VStack(alignment: .leading, spacing: 2) {
                                ForEach(offlineSuggestions, id: \.identifier) { hit in
                                    suggestionRow(action: {
                                        selectZone(hit.identifier, preferredLabel: hit.matchedName)
                                    }, label: {
                                        offlineSuggestionLabel(hit)
                                    })
                                }
                                ForEach(onlineHits, id: \.self) { hit in
                                    suggestionRow(action: {
                                        addOnlineHit(hit)
                                    }, label: {
                                        onlineSuggestionLabel(hit)
                                    })
                                }
                            }
                            .padding(6)
                            .background(suggestionPanelBackground)
                        }

                        Text(L10n.string("Choose an IANA time zone or the local system, then click Add."))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .task(id: zoneQuery) {
                        await refreshOnlineHits()
                    }
                } label: {
                    L10n.text("Add city").font(.system(size: 13, weight: .semibold))
                }

                GroupBox {
                    VStack(spacing: 0) {
                        ForEach(store.cities.indices, id: \.self) { index in
                            cityRow(index)
                            if index < store.cities.count - 1 {
                                Divider()
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    HStack {
                        Button(L10n.string("Sort by GMT offset")) {
                            store.sortCitiesByOffset()
                        }
                        Spacer()
                        Button(L10n.string("Restore defaults"), role: .destructive) {
                            showRestoreConfirmation = true
                        }
                    }
                    .padding(.top, 10)
                    .confirmationDialog(
                        L10n.string("Restore default cities?"),
                        isPresented: $showRestoreConfirmation,
                        titleVisibility: .visible
                    ) {
                        Button(L10n.string("Restore"), role: .destructive) {
                            store.restoreDefaultCities()
                        }
                    }
                } label: {
                    L10n.text("Cities").font(.system(size: 13, weight: .semibold))
                }

                GroupBox {
                    Picker(L10n.string("Menubar shows"), selection: primaryBinding) {
                        ForEach(store.cities) { city in
                            Text(city.label).tag(Optional(city.id))
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                } label: {
                    L10n.text("Primary city").font(.system(size: 13, weight: .semibold))
                }
            }
            .padding(16)
        }
    }

    @ViewBuilder
    private func cityRow(_ index: Int) -> some View {
        let city = store.cities[index]
        HStack(spacing: 10) {
            TextField(text: Binding(
                get: { store.cities[index].label },
                set: { store.renameCity(id: city.id, to: $0) }
            )) {
                EmptyView()
            }
            .roundedField()
            .multilineTextAlignment(.leading)
            .frame(width: 140)

            Toggle(L10n.string("DST +1h"), isOn: dstBinding(city))
                .toggleStyle(.checkbox)
                .font(.system(size: 11))
                .frame(width: 100, alignment: .leading)
                .help(L10n.string("Manual daylight saving: shifts this clock one hour."))

            Text(zoneTitle(city))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(zoneTitle(city))

            reorderButton(systemImage: "chevron.up", size: 14) {
                store.moveCity(from: index, to: index - 1)
            }
            .disabled(index == 0)
            .help(L10n.string("Move up"))

            reorderButton(systemImage: "chevron.down", size: 14) {
                store.moveCity(from: index, to: index + 2)
            }
            .disabled(index >= store.cities.count - 1)
            .help(L10n.string("Move down"))

            Button {
                store.removeCity(id: city.id)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 12))
                    .frame(width: 26, height: 24)
                    .contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .disabled(store.cities.count <= 1)
            .padding(.leading, 10)
            .help(L10n.string("Remove"))
        }
        .padding(.vertical, 6)
    }

    private func reorderButton(
        systemImage: String,
        size: CGFloat,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size, weight: .semibold))
                .frame(width: 26, height: 24)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
    }

    // MARK: - Display tab

    private var displayTab: some View {
        Form {
            Section {
                Picker(L10n.string("Hour cycle"), selection: settingsBinding(\.hourCycle)) {
                    Text(L10n.string("24h")).tag(HourCycle.h24)
                    Text(L10n.string("12h")).tag(HourCycle.h12)
                }
                Picker(L10n.string("Date component"), selection: settingsBinding(\.dateComponent)) {
                    Text(L10n.string("None")).tag(DateComponent.none)
                    Text(L10n.string("Day")).tag(DateComponent.day)
                    Text(L10n.string("Month and day")).tag(DateComponent.monthDay)
                    Text(L10n.string("Year, month and day")).tag(DateComponent.yearMonthDay)
                }
                Picker(L10n.string("Date order"), selection: settingsBinding(\.dateOrder)) {
                    Text(L10n.string("ISO (2026-09-04)")).tag(DateOrder.iso)
                    Text(L10n.string("US (09/04/2026)")).tag(DateOrder.usa)
                    Text(L10n.string("EU-BR (04/09/2026)")).tag(DateOrder.europeBrazil)
                }
            } header: {
                L10n.text("Date and time")
            }

            Section {
                HStack {
                    Slider(value: fontSizeBinding, in: 11...22, step: 1)
                    Text("\(store.settings.statusFontSize) pt")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 48, alignment: .trailing)
                }
                Picker(L10n.string("Menubar background"), selection: backgroundBinding) {
                    Text(L10n.string("Transparent")).tag("transparent")
                    Text(L10n.string("Blue-Indigo")).tag("blueIndigo")
                    Text(L10n.string("Orange-Pink")).tag("orangePink")
                    Text(L10n.string("Green-Teal")).tag("greenTeal")
                    Text(L10n.string("Custom gradient")).tag("custom")
                }
                if case .gradientCustom = store.settings.statusBackground {
                    HStack {
                        ColorPicker(L10n.string("From"), selection: gradientFromBinding)
                        ColorPicker(L10n.string("To"), selection: gradientToBinding)
                    }
                }
                HStack {
                    L10n.text("Preview")
                        .foregroundStyle(.secondary)
                    Spacer()
                    StatusLabelView(store: store)
                        .frame(height: 24)
                        .frame(maxWidth: 300)
                }
            } header: {
                L10n.text("Menubar")
            }

            Section {
                Toggle(L10n.string("Analog clock"), isOn: flagBinding(\.showAnalogClock))
                HStack {
                    Slider(value: rowFontSizeBinding, in: 13...22, step: 1)
                    Text("\(store.settings.rowFontSize) pt")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 48, alignment: .trailing)
                }
                Toggle(L10n.string("Unix epoch"), isOn: flagBinding(\.showEpoch))
                Toggle(
                    L10n.string("24h secondary time"),
                    isOn: flagBinding(\.showSecondary24h)
                )
                .disabled(store.settings.hourCycle == .h24)
                Picker(L10n.string("GMT position"), selection: settingsBinding(\.gmtPosition)) {
                    Text(L10n.string("Under name")).tag(GmtPosition.underName)
                    Text(L10n.string("Under time")).tag(GmtPosition.underTime)
                }
                Picker(L10n.string("Click copies"), selection: settingsBinding(\.clickCopyFormat)) {
                    Text(L10n.string("Copy ISO 8601")).tag(CopyFormat.iso)
                    Text(L10n.string("Copy epoch unix")).tag(CopyFormat.epoch)
                    Text(L10n.string("Copy HH:mm")).tag(CopyFormat.short)
                }
            } header: {
                L10n.text("Panel rows")
            }

            Section {
                Picker(L10n.string("Density"), selection: densityBinding) {
                    Text(L10n.string("TLDR")).tag("tldr")
                    Text(L10n.string("Classic")).tag("classic")
                    Text(L10n.string("Decorated")).tag("decorated")
                    Text(L10n.string("Custom")).tag("custom")
                }

                Toggle(L10n.string("Seconds"), isOn: flagBinding(\.showSeconds))
                Toggle(L10n.string("Date"), isOn: flagBinding(\.showDate))
                Toggle(L10n.string("GMT offset"), isOn: flagBinding(\.showGMTOffset))
                Toggle(L10n.string("Relative day"), isOn: flagBinding(\.showRelativeDay))
            } header: {
                L10n.text("Information")
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Display bindings

    private var densityBinding: Binding<String> {
        Binding(
            get: {
                if store.settings.flags == DensityPreset.flags(for: store.settings.density) {
                    return store.settings.density.rawValue
                }
                return "custom"
            },
            set: { newValue in
                guard let density = Density(rawValue: newValue) else { return }
                store.applyDensity(density)
            }
        )
    }

    private func flagBinding(_ keyPath: WritableKeyPath<ElementFlags, Bool>) -> Binding<Bool> {
        Binding(
            get: { store.settings.flags[keyPath: keyPath] },
            set: { newValue in
                store.modifySettings { $0.flags[keyPath: keyPath] = newValue }
            }
        )
    }

    private func settingsBinding<T: Hashable>(
        _ keyPath: WritableKeyPath<DisplaySettings, T>
    ) -> Binding<T> {
        Binding(
            get: { store.settings[keyPath: keyPath] },
            set: { newValue in
                store.modifySettings { $0[keyPath: keyPath] = newValue }
            }
        )
    }

    private var fontSizeBinding: Binding<Double> {
        Binding(
            get: { Double(store.settings.statusFontSize) },
            set: { newValue in
                store.modifySettings { $0.statusFontSize = Int(newValue) }
            }
        )
    }

    private var rowFontSizeBinding: Binding<Double> {
        Binding(
            get: { Double(store.settings.rowFontSize) },
            set: { newValue in
                store.modifySettings { $0.rowFontSize = Int(newValue) }
            }
        )
    }

    private var backgroundBinding: Binding<String> {
        Binding(
            get: {
                switch store.settings.statusBackground {
                case .transparent: return "transparent"
                case .gradientPreset(let preset): return preset.rawValue
                case .gradientCustom: return "custom"
                }
            },
            set: { newValue in
                store.modifySettings { settings in
                    switch newValue {
                    case "transparent": settings.statusBackground = .transparent
                    case "custom": settings.statusBackground = .gradientCustom
                    default:
                        if let preset = GradientPreset(rawValue: newValue) {
                            settings.statusBackground = .gradientPreset(preset)
                        }
                    }
                }
            }
        )
    }

    private var gradientFromBinding: Binding<Color> {
        Binding(
            get: { Color(hex: store.settings.gradientFromHex) },
            set: { newColor in
                store.modifySettings { $0.gradientFromHex = newColor.hexString }
            }
        )
    }

    private var gradientToBinding: Binding<Color> {
        Binding(
            get: { Color(hex: store.settings.gradientToHex) },
            set: { newColor in
                store.modifySettings { $0.gradientToHex = newColor.hexString }
            }
        )
    }

    // MARK: - Actions

    /// Offline hits first (ranked, instant). A hit is only suppressed when
    /// the list already has a city with the SAME zone AND the same label —
    /// different cities may share a time zone (Curitiba x Sao Paulo).
    private var offlineSuggestions: [ZoneSearchHit] {
        ZoneSearch.search(zoneQuery).filter { hit in
            !isOwned(identifier: hit.identifier, label: hit.matchedName)
        }
    }

    private func isOwned(identifier: String, label: String) -> Bool {
        let folded = ZoneSearch.fold(label)
        return store.cities.contains { city in
            guard case .zone(let owned) = city.source, owned == identifier else { return false }
            return ZoneSearch.fold(city.label) == folded
        }
    }

    private func refreshOnlineHits() async {
        let query = zoneQuery.trimmingCharacters(in: .whitespaces)
        guard query.count >= 3 else {
            onlineHits = []
            return
        }

        do {
            // Debounce kept short so the list feels attached to typing;
            // stale results stay visible until the fresh ones replace them.
            try await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            let hits = try await OnlineZoneSearchService.shared.search(query, language: interfaceLanguageCode())
            guard !Task.isCancelled else { return }
            // Suppress only against the offline hits actually displayed,
            // never against ranks the user cannot see.
            let displayed = Set(offlineSuggestions.map(\.identifier))
            onlineHits = hits
                .filter { hit in
                    !displayed.contains(hit.timezone) && !isOwned(identifier: hit.timezone, label: hit.name)
                }
                .sorted { a, b in
                    // Predictable order: exact name match first, then by
                    // population (bigger cities before villages).
                    let exactA = a.name.lowercased() == query.lowercased()
                    let exactB = b.name.lowercased() == query.lowercased()
                    if exactA != exactB { return exactA }
                    return (b.population ?? 0) < (a.population ?? 0)
                }
        } catch is CancellationError {
            // Query changed; the newer task owns the results now.
        } catch {
            // No network, timeout, bad payload: keep what is on screen.
        }
    }

    private func addOnlineHit(_ hit: GeoSearchHit) {
        store.addCity(CityClock(label: hit.name, source: .zone(hit.timezone)))
        onlineHits.removeAll { $0 == hit }
        newZone = ""
        zoneQuery = ""
    }

    private func offlineSuggestionLabel(_ hit: ZoneSearchHit) -> some View {
        HStack(spacing: 4) {
            Text(hit.matchedName)
                .font(.system(size: 12, weight: .medium))
            Text(Self.zoneDisplayName(hit.identifier))
                .foregroundStyle(.tertiary)
            Spacer()
            gmtBadge(hit.identifier)
        }
    }

    private func onlineSuggestionLabel(_ hit: GeoSearchHit) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "globe")
                .font(.system(size: 9))
                .foregroundStyle(.tertiary)
            Text(hit.subtitle)
            Spacer()
            gmtBadge(hit.timezone)
        }
    }

    private var suggestionPanelBackground: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(Color(nsColor: .controlBackgroundColor))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color.secondary.opacity(0.3))
            )
    }

    private func suggestionRow<Label: View>(
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                label()
            }
            .font(.system(size: 11))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func gmtBadge(_ identifier: String) -> some View {
        Text(ClockFormatter.gmtOffsetString(
            TimeZone(identifier: identifier) ?? .current, at: store.now
        ))
        .font(.system(size: 10).monospacedDigit())
        .foregroundStyle(.secondary)
    }

    private func interfaceLanguageCode() -> String {
        let preferred = Locale.preferredLanguages.first ?? "en"
        if preferred.hasPrefix("pt") { return "pt" }
        if preferred.hasPrefix("es") { return "es" }
        return "en"
    }

    /// Picker rows carry the live GMT offset so choosing a zone is an
    /// informed decision (this is what disambiguates Curitiba x Currie).
    private func pickerLabel(_ identifier: String) -> String {
        if identifier == Self.localSentinel {
            return "\(L10n.string("Local system")) — \(ClockFormatter.gmtOffsetString(.current, at: store.now))"
        }
        let zone = TimeZone(identifier: identifier) ?? .current
        return "\(Self.zoneDisplayName(identifier)) — \(ClockFormatter.gmtOffsetString(zone, at: store.now))"
    }

    private var zonePickerBinding: Binding<String> {
        Binding(
            get: { newZone },
            set: { newValue in
                // The "Select" row is display-only; picking it changes nothing.
                guard newValue != Self.selectSentinel else { return }
                selectZone(newValue)
            }
        )
    }
    private func selectZone(_ identifier: String, preferredLabel: String? = nil) {
        newZone = identifier
        selectedLabel = preferredLabel
        if identifier == Self.localSentinel {
            zoneQuery = ""
        } else {
            zoneQuery = preferredLabel ?? Self.zoneDisplayName(identifier)
        }
    }

    private func addSelected() {
        guard !newZone.isEmpty else { return }
        if newZone == Self.localSentinel {
            store.addCity(CityClock(label: L10n.string("Local"), source: .local))
        } else {
            let label = selectedLabel
                ?? Self.zoneDisplayName(newZone)
                    .split(separator: "/").last.map(String.init)
                ?? newZone
            store.addCity(CityClock(label: label, source: .zone(newZone)))
        }
        newZone = ""
        zoneQuery = ""
        selectedLabel = nil
    }

    private var primaryBinding: Binding<UUID?> {
        Binding(
            get: { store.primaryCityID ?? store.cities.first?.id },
            set: { store.setPrimaryCity(id: $0) }
        )
    }

    private func dstBinding(_ city: CityClock) -> Binding<Bool> {
        Binding(
            get: { city.manualDST },
            set: { store.setManualDST(id: city.id, enabled: $0) }
        )
    }

    // MARK: - Display names

    private static func zoneDisplayName(_ identifier: String) -> String {
        identifier.replacingOccurrences(of: "_", with: " ")
    }

    private func zoneTitle(_ city: CityClock) -> String {
        switch city.source {
        case .local: return L10n.string("Local system")
        case .zone(let identifier): return Self.zoneDisplayName(identifier)
        }
    }
}

// MARK: - Field styling

extension GeoSearchHit {
    /// "Beijing, Beijing, China" style subtitle for online rows.
    var subtitle: String {
        var parts = [name]
        if let admin1, !admin1.isEmpty, admin1 != name { parts.append(admin1) }
        if let country, !country.isEmpty { parts.append(country) }
        return parts.joined(separator: ", ")
    }
}

extension View {
    func roundedField() -> some View { modifier(RoundedField()) }
}

/// Plain-style field with its own border: macOS 26+ grouped Forms center
/// field content, and plain text stays leading-aligned inside a custom
/// background.
private struct RoundedField: ViewModifier {
    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(Color.secondary.opacity(0.35))
                    )
            )
    }
}
