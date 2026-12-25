import Foundation

/// Resolves the on-disk URL used for Accessibility drag-and-drop and Finder reveal.
public enum AccessibilitySetupBundle {
    public struct Resolution: Equatable, Sendable {
        /// URL written to the drag pasteboard. The `.app` bundle when one exists.
        public let dragURL: URL
        /// URL selected by Reveal in Finder.
        public let revealURL: URL
        /// True when `Bundle.main` (or the supplied URL) is a macOS application bundle.
        public let isAppBundle: Bool

        public var canDragToAccessibilityList: Bool { isAppBundle }

        public init(dragURL: URL, revealURL: URL, isAppBundle: Bool) {
            self.dragURL = dragURL
            self.revealURL = revealURL
            self.isAppBundle = isAppBundle
        }
    }

    public static func isApplicationBundle(_ url: URL) -> Bool {
        url.pathExtension.lowercased() == "app"
    }

    /// Pure resolution used by the setup UI and unit tests.
    public static func resolve(bundleURL: URL, executableURL: URL?) -> Resolution {
        let standardizedBundle = bundleURL.standardizedFileURL
        if isApplicationBundle(standardizedBundle) {
            return Resolution(
                dragURL: standardizedBundle,
                revealURL: standardizedBundle,
                isAppBundle: true
            )
        }
        let fallback = (executableURL ?? bundleURL).standardizedFileURL
        return Resolution(dragURL: fallback, revealURL: fallback, isAppBundle: false)
    }

    public static func current(bundle: Bundle = .main) -> Resolution {
        resolve(bundleURL: bundle.bundleURL, executableURL: bundle.executableURL)
    }
}
