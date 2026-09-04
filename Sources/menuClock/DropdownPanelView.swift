import SwiftUI
import menuClockCore

/// The dropdown panel: header with the primary city, world-clock rows
/// sorted by live GMT offset (descending), and a small footer.
struct DropdownPanelView: View {
    let store: ClockStore

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            ForEach(displayCities) { city in
                CityClockRow(store: store, city: city)
                Divider()
                    .padding(.leading, 12)
            }

            footer
        }
        .frame(width: 320)
    }

    private var displayCities: [CityClock] {
        DefaultCities.sortedByOffset(store.cities, at: store.now)
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(store.primaryCity?.label ?? "-")
                        .font(.system(size: 13, weight: .semibold))
                    if store.primaryCity?.source.isLocal == true {
                        LocalBadge()
                    }
                }
                Text(ClockFormatter.gmtOffsetString(store.primaryTimeZone, at: store.now))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(ClockFormatter.timeString(
                store.now,
                timeZone: store.primaryTimeZone,
                hourCycle: store.settings.hourCycle,
                showSeconds: store.settings.flags.showSeconds
            ))
            .font(.system(size: 26, weight: .bold).monospacedDigit())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var footer: some View {
        HStack {
            Button {
                NSApp.terminate(nil)
            } label: {
                L10n.text("Quit")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
