// SPDX-License-Identifier: GPL-2.0
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "menuClock",
    platforms: [
        .macOS(.v14),
    ],
    targets: [
        .target(
            name: "menuClockCore",
            path: "Sources/menuClockCore"
        ),
        .executableTarget(
            name: "menuClock",
            dependencies: ["menuClockCore"],
            path: "Sources/menuClock",
            resources: [
                .process("Resources"),
            ]
        ),
        .testTarget(
            name: "menuClockTests",
            dependencies: ["menuClockCore"],
            path: "Tests/menuClockTests"
        ),
    ]
)
