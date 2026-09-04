import SwiftUI
import menuClockCore

/// Placeholder for C6/C7: the real Cities and Display tabs.
struct SettingsView: View {
    let store: ClockStore

    var body: some View {
        VStack {
            L10n.text("Settings")
                .font(.headline)
        }
        .frame(width: 440, height: 360)
    }
}
