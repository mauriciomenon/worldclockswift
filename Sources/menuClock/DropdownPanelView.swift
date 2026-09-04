import SwiftUI
import menuClockCore

/// The dropdown panel: header with the primary city, world-clock rows
/// sorted by live GMT offset (descending), and a small footer.
struct DropdownPanelView: View {
    let store: ClockStore
    var onOpenSettings: () -> Void = {}

    @State private var headerCopyFeedback = CopyFeedback()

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
        Button {
            headerCopyFeedback.perform(
                .iso, date: store.now, timeZone: store.primaryTimeZone
            )
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(store.primaryCity?.label ?? "-")
                            .font(.system(size: 13, weight: .semibold))
                        if store.primaryCity?.source.isLocal == true {
                            LocalBadge()
                        }
                    }
                    Text(ClockFormatter.gmtOffsetString(
                        store.primaryTimeZone,
                        at: store.now,
                        extraSeconds: store.primaryCity?.extraSeconds ?? 0
                    ))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                }
                Spacer()
                Text(ClockFormatter.timeString(
                    store.now,
                    timeZone: store.primaryTimeZone,
                    hourCycle: store.settings.hourCycle,
                    showSeconds: store.settings.flags.showSeconds,
                    dstExtraSeconds: store.primaryCity?.extraSeconds ?? 0
                ))
                .font(.system(size: 26, weight: .bold).monospacedDigit())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .copyActions(
            date: store.now,
            timeZone: store.primaryTimeZone,
            feedback: headerCopyFeedback
        )
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Button {
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help(L10n.string("Quit"))

            Button {
                onOpenSettings()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help(L10n.string("Settings"))

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
