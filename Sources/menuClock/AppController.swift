import AppKit
import SwiftUI
import menuClockCore

/// AppKit shell: owns the status item, the dropdown popover and (from C6)
/// the settings window.
@MainActor
final class AppController: NSObject, NSApplicationDelegate {
    let store: ClockStore
    private var statusItem: NSStatusItem?
    private lazy var popover: NSPopover = {
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: DropdownPanelView(store: store)
        )
        return popover
    }()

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

        button.action = #selector(statusItemClicked)
        button.target = self

        // Debug hook: MENUCLOCK_DEBUG_OPEN=1 opens the panel right away
        // (used by the visual verification loop).
        if ProcessInfo.processInfo.environment["MENUCLOCK_DEBUG_OPEN"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                self?.statusItemClicked()
            }
        }
    }

    @objc private func statusItemClicked() {
        guard let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.shutdown()
        if popover.isShown {
            popover.performClose(nil)
        }
        if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
        }
    }
}
