import AppKit
import menuClockCore

let app = NSApplication.shared
let store = ClockStore()
let controller = AppController(store: store)
app.delegate = controller
app.setActivationPolicy(.accessory)
app.run()
