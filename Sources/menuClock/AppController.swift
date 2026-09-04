import AppKit
import SwiftUI
import menuClockCore

/// AppKit shell: owns the status item, the dropdown popover and the
/// settings window. The popover arrives in C4 and settings in C6.
@MainActor
final class AppController: NSObject, NSApplicationDelegate {
    let store: ClockStore
    private var statusItem: NSStatusItem?

    init(store: ClockStore) {
        self.store = store
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        store.startClock()

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = item.button else {
            NSApp.terminate(nil)
            return
        }

        let thickness = NSStatusBar.system.thickness
        let hosting = NSHostingView(rootView: StatusLabelView(store: store))
        let size = hosting.fittingSize
        let width = max(ceil(size.width), 24)
        hosting.frame = NSRect(x: 0, y: (thickness - size.height) / 2, width: width, height: size.height)
        hosting.autoresizingMask = [.width, .height]
        button.addSubview(hosting)
        item.length = width
        statusItem = item

        // Temporary escape hatch until the popover lands (C4).
        let menu = NSMenu()
        menu.addItem(NSMenuItem(
            title: "Quit menuClock",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        ))
        item.menu = menu
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.shutdown()
        if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
        }
    }
}
