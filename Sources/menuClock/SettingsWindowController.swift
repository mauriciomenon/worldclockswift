// SPDX-License-Identifier: GPL-2.0
import AppKit
import SwiftUI
import menuClockCore

/// Owns the settings NSWindow. Accessory (LSUIElement) apps never become
/// active on their own, so showing settings must also activate the app
/// or the window appears without key focus and text fields stay dead.
@MainActor
final class SettingsWindowController {
    private var window: NSWindow?
    private let store: ClockStore

    init(store: ClockStore) {
        self.store = store
    }

    func show() {
        let window = ensureWindow()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func ensureWindow() -> NSWindow {
        if let window {
            return window
        }
        let window = NSWindow(contentViewController: NSHostingController(
            rootView: SettingsView(store: store)
        ))
        window.title = L10n.string("Settings")
        window.styleMask = [.titled, .closable]
        window.setContentSize(NSSize(width: 600, height: 500))
        window.isReleasedWhenClosed = false
        window.center()
        self.window = window
        return window
    }
}
