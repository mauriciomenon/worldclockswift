// SPDX-License-Identifier: GPL-2.0
import AppKit
import SwiftUI
import os
import menuClockCore

/// AppKit shell: owns the status item, the dropdown popover and the
/// settings window.
@MainActor
final class AppController: NSObject, NSApplicationDelegate {
    let store: ClockStore
    private var statusItem: NSStatusItem?
    private var settingsWindowController: SettingsWindowController?

    private lazy var popover: NSPopover = {
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: DropdownPanelView(store: store, onOpenSettings: { [weak self] in
                self?.openSettings()
            })
        )
        return popover
    }()

    init(store: ClockStore) {
        self.store = store
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        store.startClock()
        settingsWindowController = SettingsWindowController(store: store)

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item

        guard let button = item.button else {
            Logger(subsystem: "br.menon.menuClock", category: "launch").fault(
                "NSStatusItem.button is nil; cannot start, terminating"
            )
            NSApp.terminate(nil)
            return
        }

        // The hosting view fills the button; the label reports its real
        // content width and the status item length follows it, so nothing
        // clips regardless of font size or label components. Seed from the
        // unconstrained fitting size to avoid a clipped first frame.
        let hosting = NSHostingView(rootView: StatusLabelView(
            store: store,
            onWidthChange: { [weak self] width in
                self?.updateStatusItemWidth(width)
            }
        ))
        item.length = max(ceil(hosting.fittingSize.width) + 2, 24)
        hosting.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: button.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: button.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: button.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: button.bottomAnchor),
        ])

        button.action = #selector(statusItemClicked)
        button.target = self

        // Debug hooks: MENUCLOCK_DEBUG_OPEN=1 opens the panel and
        // MENUCLOCK_DEBUG_SETTINGS=1 opens settings right after launch
        // (used by the visual verification loop).
        let environment = ProcessInfo.processInfo.environment
        if environment["MENUCLOCK_DEBUG_OPEN"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                self?.statusItemClicked()
            }
        }
        if environment["MENUCLOCK_DEBUG_SETTINGS"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                self?.openSettings()
            }
        }
    }

    private func updateStatusItemWidth(_ contentWidth: CGFloat) {
        guard let item = statusItem else { return }
        let width = max(ceil(contentWidth) + 2, 24)
        if item.length != width {
            item.length = width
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

    @objc private func openSettings() {
        settingsWindowController?.show()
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
