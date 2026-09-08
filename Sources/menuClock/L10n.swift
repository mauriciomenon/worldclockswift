// SPDX-License-Identifier: GPL-2.0
import SwiftUI

/// Single place that localizes. Every user-facing string goes through here
/// so the lookup hits Bundle.module (bare executables would silently miss
/// with the default main-bundle lookup).
enum L10n {
    static func text(_ key: String) -> Text {
        Text(LocalizedStringKey(key), bundle: .module)
    }

    static func string(_ key: String) -> String {
        String(localized: String.LocalizationValue(key), bundle: .module)
    }
}
