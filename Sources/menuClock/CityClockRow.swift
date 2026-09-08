// SPDX-License-Identifier: GPL-2.0
import SwiftUI
import menuClockCore

/// One world-clock row in the dropdown: analog face on the left rail, name
/// and details in the middle, digital times right-aligned. Visible details
/// follow the density flags.
struct CityClockRow: View {
    let store: ClockStore
    let city: CityClock

    @State private var hovered = false
    @State private var copyFeedback = CopyFeedback()

    var body: some View {
        Button {
            copyFeedback.perform(
                store.settings.clickCopyFormat,
                date: store.now,
                timeZone: city.timeZone,
                dstExtraSeconds: city.extraSeconds
            )
        } label: {
            rowLayout
        }
        .buttonStyle(.plain)
        .copyActions(
            dateProvider: { [weak store] in store?.now ?? Date() },
            timeZone: city.timeZone,
            dstExtraSeconds: city.extraSeconds,
            feedback: copyFeedback
        )
        .onHover { hovered = $0 }
    }

    private var rowLayout: some View {
        // Fixed-width left rail so every analog face lines up in one
        // vertical column regardless of how wide the text columns are.
        HStack(spacing: 0) {
            if store.settings.flags.showAnalogClock {
                AnalogClockView(
                    date: store.now,
                    timeZone: city.timeZone,
                    dstExtraSeconds: city.extraSeconds
                )
                .frame(width: 56)
                leftColumn
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 8)
            } else {
                leftColumn
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 12)
            }
            rightColumn
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .background(hovered ? Color.primary.opacity(0.06) : Color.clear)
        .contentShape(.rect)
    }

    private var showsSecondary24h: Bool {
        // A 24h secondary under an already-24h main time is pure noise.
        store.settings.flags.showSecondary24h && store.settings.hourCycle == .h12
    }

    private var leftColumn: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Text(city.label)
                    .font(.system(size: max(CGFloat(store.settings.rowFontSize) - 4, 11), weight: .medium))
                    .lineLimit(1)
                if city.source.isLocal {
                    LocalBadge()
                }
            }
            if showsGMTUnderName {
                Text(gmtText)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            if store.settings.flags.showRelativeDay, !relativeDayKey.isEmpty {
                L10n.text(relativeDayKey)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var rightColumn: some View {
        VStack(alignment: .trailing, spacing: 1) {
            if store.settings.flags.showDate, store.settings.dateComponent != .none {
                Text(ClockFormatter.dateString(
                    store.now,
                    timeZone: city.timeZone,
                    component: store.settings.dateComponent,
                    order: store.settings.dateOrder,
                    dstExtraSeconds: city.extraSeconds
                ))
                .font(.system(size: 10).monospacedDigit())
                .foregroundStyle(.secondary)
            }
            Text(ClockFormatter.timeString(
                store.now,
                timeZone: city.timeZone,
                hourCycle: store.settings.hourCycle,
                showSeconds: store.settings.flags.showSeconds,
                dstExtraSeconds: city.extraSeconds
            ))
            .font(.system(size: CGFloat(store.settings.rowFontSize), weight: .semibold).monospacedDigit())
            if showsGMTUnderTime {
                Text(gmtText)
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            if showsSecondary24h {
                Text(ClockFormatter.secondary24hString(
                    store.now, timeZone: city.timeZone, dstExtraSeconds: city.extraSeconds
                ))
                .font(.system(size: 10).monospacedDigit())
                .foregroundStyle(.secondary)
            }
            if store.settings.flags.showEpoch {
                Text(ClockFormatter.epochString(store.now))
                    .font(.system(size: 9).monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private var showsGMTUnderName: Bool {
        store.settings.flags.showGMTOffset && store.settings.gmtPosition == .underName
    }

    private var showsGMTUnderTime: Bool {
        store.settings.flags.showGMTOffset && store.settings.gmtPosition == .underTime
    }

    private var gmtText: String {
        ClockFormatter.gmtOffsetString(
            city.timeZone, at: store.now, extraSeconds: city.extraSeconds
        )
    }

    /// Compared against the primary city's effective calendar day (its own
    /// manual DST included).
    private var relativeDayKey: String {
        let offset = ClockFormatter.dayOffset(
            from: store.now, in: city.timeZone,
            to: store.now, in: store.primaryTimeZone,
            fromExtraSeconds: city.extraSeconds,
            toExtraSeconds: store.primaryCity?.extraSeconds ?? 0
        )
        switch offset {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        default: return offset > 0 ? "+\(offset)d" : "\(offset)d"
        }
    }
}

struct LocalBadge: View {
    var body: some View {
        L10n.text("Local")
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(Color.secondary.opacity(0.2), in: Capsule())
    }
}
