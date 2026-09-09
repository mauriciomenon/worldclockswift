// SPDX-License-Identifier: GPL-2.0
import SwiftUI
import menuClockCore

/// Tiny analog clock face drawn with Canvas. `date` arrives as a value so
/// the whole panel re-draws at 1 Hz; the second hand snaps to whole seconds
/// and hands are never animated (keeps CPU trivial per the plan).
struct AnalogClockView: View {
    let date: Date
    let timeZone: TimeZone
    var dstExtraSeconds: Int = 0
    var size: CGFloat = 44

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Canvas { context, canvasSize in
            let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
            let radius = min(canvasSize.width, canvasSize.height) / 2 - 1

            let face = colorScheme == .dark ? Color(white: 0.14) : .white
            let ink = colorScheme == .dark ? Color.white : Color.black

            let faceRect = CGRect(
                x: center.x - radius, y: center.y - radius,
                width: radius * 2, height: radius * 2
            )
            context.fill(Path(ellipseIn: faceRect), with: .color(face))
            context.stroke(Path(ellipseIn: faceRect), with: .color(ink.opacity(0.25)), lineWidth: 0.5)

            for tick in 0..<12 {
                let angle = Double(tick) * 30
                var path = Path()
                path.move(to: point(center, degrees: angle, distance: radius * 0.8))
                path.addLine(to: point(center, degrees: angle, distance: radius * 0.9))
                context.stroke(path, with: .color(ink.opacity(0.5)), lineWidth: 1)
            }

            // Quarter-hour numerals (12/3/6/9) so the face is readable;
            // they live inside the existing radius on purpose.
            let numerals: [(Double, String)] = [(0, "12"), (90, "3"), (180, "6"), (270, "9")]
            for (angle, label) in numerals {
                context.draw(
                    Text(label)
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(ink.opacity(0.85)),
                    at: point(center, degrees: angle, distance: radius * 0.6)
                )
            }

            var calendar = Calendar(identifier: .gregorian)
            // Fixed-offset semantics, shared with the digital rendering: the
            // manual DST shift joins the zone offset instead of moving the
            // instant, so hands and digits can never disagree.
            let effective = TimeZone(
                secondsFromGMT: timeZone.secondsFromGMT(for: date) + dstExtraSeconds
            ) ?? timeZone
            calendar.timeZone = effective
            let components = calendar.dateComponents([.hour, .minute, .second], from: date)
            let hour = Double(components.hour ?? 0)
            let minute = Double(components.minute ?? 0)
            let second = Double(components.second ?? 0)

            hand(&context, center: center, angle: (hour.truncatingRemainder(dividingBy: 12) + minute / 60) * 30,
                 length: radius * 0.45, width: 2, color: ink)
            hand(&context, center: center, angle: (minute + second / 60) * 6,
                 length: radius * 0.7, width: 1.5, color: ink)
            hand(&context, center: center, angle: second * 6,
                 length: radius * 0.8, width: 0.75, color: .red)

            let dotRect = CGRect(x: center.x - 1.5, y: center.y - 1.5, width: 3, height: 3)
            context.fill(Path(ellipseIn: dotRect), with: .color(ink))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func hand(
        _ context: inout GraphicsContext,
        center: CGPoint,
        angle: Double,
        length: CGFloat,
        width: CGFloat,
        color: Color
    ) {
        var path = Path()
        path.move(to: center)
        path.addLine(to: point(center, degrees: angle, distance: length))
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    /// Clock angle: 0 degrees at 12 o'clock, growing clockwise.
    private func point(_ center: CGPoint, degrees: Double, distance: CGFloat) -> CGPoint {
        let radians = (degrees - 90) * .pi / 180
        return CGPoint(
            x: center.x + CGFloat(cos(radians)) * distance,
            y: center.y + CGFloat(sin(radians)) * distance
        )
    }
}
