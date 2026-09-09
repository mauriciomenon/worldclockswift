// SPDX-License-Identifier: GPL-2.0
import SwiftUI
import menuClockCore

/// Text rendered inside the status item. A real SwiftUI view hosted by
/// NSHostingView, so font size, gradient backgrounds and any component
/// combination render exactly (the whole reason for the NSStatusItem path).
/// Reading `store` here makes the menubar label reactive at 1 Hz.
///
/// `fixedSize` is what keeps the label from ever clipping: the measured
/// width is always the IDEAL text width (a constrained Text would truncate
/// and report the stale proposal), so the status item length follows the
/// content exactly when seconds, date or epoch grow the label.
struct StatusLabelView: View {
    let store: ClockStore
    var onWidthChange: (CGFloat) -> Void = { _ in }

    var body: some View {
        Text(store.statusLabel)
            .font(.system(size: CGFloat(store.settings.statusFontSize)).monospacedDigit())
            .foregroundStyle(textColor)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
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

    /// White over dark gradients; over a light custom gradient the label
    /// switches to the system text color so it stays readable.
    private var textColor: Color {
        guard usesGradient else { return .primary }
        if case .gradientCustom = store.settings.statusBackground {
            let midpoint = (Color(hex: store.settings.gradientFromHex).luminance
                + Color(hex: store.settings.gradientToHex).luminance) / 2
            // Explicit black: .primary follows the system appearance and
            // would turn white-on-white in dark mode.
            if midpoint > 0.55 {
                return .black
            }
        }
        return .white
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
