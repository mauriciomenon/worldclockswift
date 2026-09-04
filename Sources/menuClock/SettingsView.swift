import SwiftUI
import menuClockCore

/// Settings window content. C6 delivers the Cities tab; Display arrives in C7.
struct SettingsView: View {
    let store: ClockStore

    @State private var newZone: String = ""

    private static let localSentinel = "__local__"

    var body: some View {
        TabView {
            citiesTab
                .tabItem { L10n.text("Cities") }
            displayTab
                .tabItem { L10n.text("Display") }
        }
        .frame(width: 480, height: 440)
    }

    // MARK: - Display tab

    private var displayTab: some View {
        Form {
            Section {
                Picker(L10n.string("Density"), selection: densityBinding) {
                    Text(L10n.string("TLDR")).tag("tldr")
                    Text(L10n.string("Classic")).tag("classic")
                    Text(L10n.string("Decorated")).tag("decorated")
                    Text(L10n.string("Custom")).tag("custom")
                }
                .pickerStyle(.segmented)

                Toggle(L10n.string("Seconds"), isOn: flagBinding(\.showSeconds))
                Toggle(L10n.string("Date"), isOn: flagBinding(\.showDate))
                Toggle(L10n.string("GMT offset"), isOn: flagBinding(\.showGMTOffset))
                Toggle(L10n.string("Relative day"), isOn: flagBinding(\.showRelativeDay))
                Toggle(L10n.string("24h secondary time"), isOn: flagBinding(\.showSecondary24h))
                Toggle(L10n.string("Unix epoch"), isOn: flagBinding(\.showEpoch))
            } header: {
                L10n.text("Information")
            }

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
                        .frame(maxWidth: 280)
                }
            } header: {
                L10n.text("Menubar")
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

    // MARK: - Cities tab

    private var citiesTab: some View {
        Form {
            Section {
                Picker(L10n.string("Time zone"), selection: $newZone) {
                    Text(L10n.string("Local system")).tag(Self.localSentinel)
                    ForEach(TimeZone.knownTimeZoneIdentifiers.sorted(), id: \.self) { identifier in
                        Text(Self.zoneDisplayName(identifier)).tag(identifier)
                    }
                }
                Button(L10n.string("Add")) { addSelected() }
                    .disabled(newZone.isEmpty)
            } header: {
                L10n.text("Add city")
            }

            Section {
                ForEach(store.cities.indices, id: \.self) { index in
                    cityRow(index)
                }
            } header: {
                L10n.text("Cities")
            } footer: {
                L10n.text("Panel rows are sorted by GMT offset automatically.")
            }

            Section {
                Picker(L10n.string("Menubar shows"), selection: primaryBinding) {
                    ForEach(store.cities) { city in
                        Text(city.label).tag(Optional(city.id))
                    }
                }
            } header: {
                L10n.text("Primary city")
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private func cityRow(_ index: Int) -> some View {
        let city = store.cities[index]
        HStack(spacing: 8) {
            TextField(L10n.string("Name"), text: Binding(
                get: { store.cities[index].label },
                set: { store.renameCity(id: city.id, to: $0) }
            ))
            .textFieldStyle(.roundedBorder)
            .frame(maxWidth: 140)

            Text(zoneTitle(city))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .help(Self.zoneDisplayName(city.source))

            Spacer()

            Button {
                store.moveCity(from: index, to: index - 1)
            } label: {
                Image(systemName: "chevron.up")
            }
            .buttonStyle(.borderless)
            .disabled(index == 0)
            .help(L10n.string("Move up"))

            Button {
                store.moveCity(from: index, to: index + 2)
            } label: {
                Image(systemName: "chevron.down")
            }
            .buttonStyle(.borderless)
            .disabled(index >= store.cities.count - 1)
            .help(L10n.string("Move down"))

            Button {
                store.removeCity(id: city.id)
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .disabled(store.cities.count <= 1)
            .help(L10n.string("Remove"))
        }
    }

    // MARK: - Actions

    private func addSelected() {
        guard !newZone.isEmpty else { return }
        if newZone == Self.localSentinel {
            store.addCity(CityClock(label: L10n.string("Local"), source: .local))
        } else {
            let label = Self.zoneDisplayName(newZone)
                .split(separator: "/").last.map(String.init) ?? newZone
            store.addCity(CityClock(label: label, source: .zone(newZone)))
        }
    }

    private var primaryBinding: Binding<UUID?> {
        Binding(
            get: { store.primaryCityID ?? store.cities.first?.id },
            set: { store.setPrimaryCity(id: $0) }
        )
    }

    // MARK: - Display names

    private static func zoneDisplayName(_ identifier: String) -> String {
        identifier.replacingOccurrences(of: "_", with: " ")
    }

    private static func zoneDisplayName(_ source: ZoneSource) -> String {
        switch source {
        case .local: return L10n.string("Local system")
        case .zone(let identifier): return Self.zoneDisplayName(identifier)
        }
    }

    private func zoneTitle(_ city: CityClock) -> String {
        switch city.source {
        case .local: return L10n.string("Local system")
        case .zone(let identifier):
            return Self.zoneDisplayName(identifier)
                .split(separator: "/").last.map(String.init) ?? identifier
        }
    }
}
