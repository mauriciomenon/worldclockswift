import AppKit

// C0 bootstrap shell: accessory process with no UI yet.
// C1 replaces this with AppController (NSStatusItem + popover + settings window).
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.run()
