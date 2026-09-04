import SwiftUI
import menuClockCore

/// Text rendered inside the status item. A real SwiftUI view hosted by
/// NSHostingView, so font size, gradient backgrounds and any component
/// combination render exactly (the whole reason for the NSStatusItem path).
/// Reading `store` here makes the menubar label reactive at 1 Hz.
///
/// The measured width is reported back so the status item length always
/// matches the real content and the label never clips.
struct StatusLabelView: View {
    let store: ClockStore
    var onWidthChange: (CGFloat) -> Void = { _ in }

    var body: some View {
        Text(store.statusLabel)
            .font(.system(size: CGFloat(store.settings.statusFontSize)).monospacedDigit())
            .foregroundStyle(usesGradient ? Color.white : Color.primary)
            .padding(.horizontal, 6)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { width in
                onWidthChange(width)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(background)
            .clipShape(usesGradient ? AnyShape(Capsule()) : AnyShape(Rectangle()))
            .contentShape(.rect)
    }

    private var usesGradient: Bool {
        store.settings.statusBackground != .transparent
    }

    @ViewBuilder
    private var background: some View {
        switch store.settings.statusBackground {
        case .transparent:
            Color.clear
        case .gradientPreset(let preset):
            LinearGradient(colors: preset.colors, startPoint: .leading, endPoint: .trailing)
        case .gradientCustom:
            LinearGradient(
                colors: [
                    Color(hex: store.settings.gradientFromHex),
                    Color(hex: store.settings.gradientToHex),
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }
}
