import SwiftUI

/// Text rendered inside the status item. A real SwiftUI view hosted by
/// NSHostingView, so font size, gradient backgrounds and any component
/// combination render exactly (the whole reason for the NSStatusItem path).
struct StatusLabelView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13).monospacedDigit())
            .foregroundStyle(.primary)
            .padding(.horizontal, 6)
            .contentShape(.rect)
    }
}
