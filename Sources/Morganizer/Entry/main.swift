// Morganizer — Dynamic Island for Mac (GoLife AB).
// AppKit + SwiftUI, built with swiftc (see scripts/build.sh). No Xcode project needed.

import AppKit

let application = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
application.delegate = delegate
application.run()
