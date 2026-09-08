// Renders the menuClock app icon (1024x1024 PNG) with CoreGraphics.
// SPDX-License-Identifier: GPL-2.0
// Run: Scripts/make_icon.swift <output.png>
// Regenerate Icon.icns after changing this file (see Scripts/build_icon.sh).

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1] : "Icon.png"
let size = 1024

let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!

let s = CGFloat(size)
let center = CGPoint(x: s / 2, y: s / 2)

// Background: deep graphite vertical gradient.
let backgroundGradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(red: 0.17, green: 0.19, blue: 0.24, alpha: 1),
        CGColor(red: 0.08, green: 0.09, blue: 0.12, alpha: 1),
    ] as CFArray,
    locations: [0, 1]
)!
context.drawLinearGradient(
    backgroundGradient,
    start: CGPoint(x: s / 2, y: s),
    end: CGPoint(x: s / 2, y: 0),
    options: []
)

// Soft radial glow behind the dial.
let glow = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(red: 0.30, green: 0.36, blue: 0.50, alpha: 0.50),
        CGColor(red: 0, green: 0, blue: 0, alpha: 0),
    ] as CFArray,
    locations: [0, 1]
)!
context.drawRadialGradient(
    glow,
    startCenter: center, startRadius: 0,
    endCenter: center, endRadius: s * 0.42,
    options: []
)

let ink = CGColor(red: 0.93, green: 0.94, blue: 0.97, alpha: 1)
let accent = CGColor(red: 0.98, green: 0.45, blue: 0.30, alpha: 1)

func point(at degrees: CGFloat, distance: CGFloat) -> CGPoint {
    let radians = (degrees - 90) * .pi / 180
    return CGPoint(
        x: center.x + cos(radians) * distance,
        y: center.y + sin(radians) * distance
    )
}

func stroke(_ from: CGPoint, _ to: CGPoint, width: CGFloat, color: CGColor) {
    context.setStrokeColor(color)
    context.setLineWidth(width)
    context.setLineCap(.round)
    context.move(to: from)
    context.addLine(to: to)
    context.strokePath()
}

let dialRadius = s * 0.30

// Dial ring.
context.setStrokeColor(ink)
context.setLineWidth(s * 0.018)
context.strokeEllipse(in: CGRect(
    x: center.x - dialRadius, y: center.y - dialRadius,
    width: dialRadius * 2, height: dialRadius * 2
))

// Quarter ticks.
for tick in 0..<4 {
    let angle = CGFloat(tick) * 90
    stroke(
        point(at: angle, distance: dialRadius * 0.80),
        point(at: angle, distance: dialRadius * 0.90),
        width: s * 0.016,
        color: ink
    )
}

// Hands at 10:09 (+ second hand), the classic watch pose.
let hourAngle = (10 + 9.0 / 60.0) * 30
let minuteAngle = 9.0 * 6
stroke(
    center, point(at: hourAngle, distance: dialRadius * 0.48),
    width: s * 0.036, color: ink
)
stroke(
    center, point(at: minuteAngle, distance: dialRadius * 0.70),
    width: s * 0.026, color: ink
)
stroke(
    center, point(at: 240, distance: dialRadius * 0.78),
    width: s * 0.012, color: accent
)

// Center pin.
context.setFillColor(ink)
context.fillEllipse(in: CGRect(
    x: center.x - s * 0.020, y: center.y - s * 0.020,
    width: s * 0.040, height: s * 0.040
))
context.setStrokeColor(accent)
context.setLineWidth(s * 0.008)
context.strokeEllipse(in: CGRect(
    x: center.x - s * 0.032, y: center.y - s * 0.032,
    width: s * 0.064, height: s * 0.064
))

// GMT arc accent, bottom-right quadrant, subtle.
context.setStrokeColor(CGColor(red: 0.98, green: 0.45, blue: 0.30, alpha: 0.85))
context.setLineWidth(s * 0.014)
let arcRadius = s * 0.40
context.addArc(
    center: center, radius: arcRadius,
    startAngle: (-90 - 34) * .pi / 180, endAngle: (-90 + 10) * .pi / 180,
    clockwise: false
)
context.strokePath()

let image = context.makeImage()!
let destination = CGImageDestinationCreateWithURL(
    URL(fileURLWithPath: outputPath) as CFURL,
    UTType.png.identifier as CFString, 1, nil
)!
CGImageDestinationAddImage(destination, image, nil)
CGImageDestinationFinalize(destination)
print("wrote \(outputPath)")
