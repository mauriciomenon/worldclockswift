import SwiftUI
import menuClockCore

/// Text rendered inside the status item. A real SwiftUI view hosted by
/// NSHostingView, so font size, gradient backgrounds and any component
/// combination render exactly (the whole reason for the NSStatusItem path).
/// Reading `store` here makes the menubar label reactive at 1 Hz.
struct StatusLabelView: View {
    let store: ClockStore

    var body: some View {
        Text(store.statusLabel)
            .font(.system(size: CGFloat(store.settings.statusFontSize)).monospacedDigit())
            .foregroundStyle(.primary)
            .padding(.horizontal, 6)
            .contentShape(.rect)
    }
}
