import SwiftUI
import menuClockCore

enum CopyFormat: String, CaseIterable {
    case epoch
    case iso
    case short

    var titleKey: String {
        switch self {
        case .epoch: return "Copy epoch unix"
        case .iso: return "Copy ISO 8601"
        case .short: return "Copy HH:mm"
        }
    }

    func text(for date: Date, timeZone: TimeZone) -> String {
        switch self {
        case .epoch: return ClockFormatter.epochString(date)
        case .iso: return ClockFormatter.iso8601String(date, timeZone: timeZone)
        case .short: return ClockFormatter.timeString(
            date, timeZone: timeZone, hourCycle: .h24, showSeconds: false)
        }
    }
}

/// Per-view copy feedback state. Holds the reset task so overlapping copies
/// restart the one-second window instead of racing to hide the badge.
@MainActor
@Observable
final class CopyFeedback {
    var visible = false
    private var resetTask: Task<Void, Never>?

    func perform(_ format: CopyFormat, date: Date, timeZone: TimeZone) {
        guard ClipboardService.copy(format.text(for: date, timeZone: timeZone)) else {
            return
        }
        resetTask?.cancel()
        visible = true
        resetTask = Task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            visible = false
        }
    }
}

/// Reusable context menu + transient feedback block for copyable views.
struct CopyActions: ViewModifier {
    let date: Date
    let timeZone: TimeZone
    let feedback: CopyFeedback

    func body(content: Content) -> some View {
        content
            .contextMenu {
                ForEach(CopyFormat.allCases, id: \.rawValue) { format in
                    Button(L10n.string(format.titleKey)) {
                        feedback.perform(format, date: date, timeZone: timeZone)
                    }
                }
            }
            .overlay(alignment: .trailing) {
                if feedback.visible {
                    L10n.text("Copied")
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.green.opacity(0.3), in: Capsule())
                        .padding(.trailing, 8)
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.15), value: feedback.visible)
    }
}

extension View {
    func copyActions(date: Date, timeZone: TimeZone, feedback: CopyFeedback) -> some View {
        modifier(CopyActions(date: date, timeZone: timeZone, feedback: feedback))
    }
}
