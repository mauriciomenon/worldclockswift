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
        }
        .frame(width: 480, height: 440)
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
