// SPDX-License-Identifier: GPL-2.0
import SwiftUI
import menuClockCore

/// Per-view copy feedback state. Holds the reset task so overlapping copies
/// restart the one-second window instead of racing to hide the badge.
@MainActor
@Observable
final class CopyFeedback {
    var visible = false
    private var resetTask: Task<Void, Never>?

    func perform(
        _ format: CopyFormat,
        date: Date,
        timeZone: TimeZone,
        dstExtraSeconds: Int = 0
    ) {
        guard ClipboardService.copy(
            format.text(for: date, timeZone: timeZone, dstExtraSeconds: dstExtraSeconds)
        ) else {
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
/// `dateProvider` is read at action time so an open context menu copies the
/// current instant, not the one from when the row rendered.
struct CopyActions: ViewModifier {
    let dateProvider: () -> Date
    let timeZone: TimeZone
    let dstExtraSeconds: Int
    let feedback: CopyFeedback

    func body(content: Content) -> some View {
        content
            .contextMenu {
                ForEach(CopyFormat.allCases, id: \.rawValue) { format in
                    Button(L10n.string(format.titleKey)) {
                        feedback.perform(
                            format,
                            date: dateProvider(),
                            timeZone: timeZone,
                            dstExtraSeconds: dstExtraSeconds
                        )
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
    func copyActions(
        dateProvider: @escaping () -> Date,
        timeZone: TimeZone,
        dstExtraSeconds: Int = 0,
        feedback: CopyFeedback
    ) -> some View {
        modifier(CopyActions(
            dateProvider: dateProvider,
            timeZone: timeZone,
            dstExtraSeconds: dstExtraSeconds,
            feedback: feedback
        ))
    }
}
