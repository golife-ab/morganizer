// Clipboard history: a floating glass tray of everything you've copied.
//
// It is deliberately NOT part of the island. Press ⌃⌥V and a tray rises from
// the bottom of the screen; ← → to choose, ↩ to paste into the app you were
// using, type to search, Esc to close. Passwords from password managers and
// anything marked concealed are never recorded, and nothing is recorded while
// privacy mode is on.

import AppKit
import WebKit
import SwiftUI
import Observation
import UniformTypeIdentifiers
import ImageIO
import Vision


final class ClipboardPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { ClipboardController.shared.hide() }
}
