// SPDX-License-Identifier: GPL-2.0
import AppKit

enum ClipboardService {
    /// Writes plain text to the general pasteboard; true when accepted.
    static func copy(_ string: String) -> Bool {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        return pasteboard.setString(string, forType: .string)
    }
}
