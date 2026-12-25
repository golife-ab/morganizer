import AppKit
import SwiftUI

enum ShelfSharing {
    static func presentSharePicker(for url: URL, relativeTo view: NSView) {
        let picker = NSSharingServicePicker(items: [url])
        let size = MorganizerTheme.Size.iconButton
        let rect = NSRect(x: 0, y: 0, width: size, height: size)
        picker.show(relativeTo: rect, of: view, preferredEdge: .minY)
    }
}

struct ShelfShareButton: View {
    let fileURL: URL

    var body: some View {
        ShelfShareButtonRepresentable(fileURL: fileURL)
            .frame(width: MorganizerTheme.Size.iconButton, height: MorganizerTheme.Size.iconButton)
    }
}

private struct ShelfShareButtonRepresentable: NSViewRepresentable {
    let fileURL: URL

    func makeCoordinator() -> Coordinator {
        Coordinator(fileURL: fileURL)
    }

    func makeNSView(context: Context) -> ShareAnchorButton {
        let button = ShareAnchorButton(frame: NSRect(
            x: 0,
            y: 0,
            width: MorganizerTheme.Size.iconButton,
            height: MorganizerTheme.Size.iconButton
        ))
        button.image = NSImage(
            systemSymbolName: "square.and.arrow.up",
            accessibilityDescription: "Share"
        )
        button.contentTintColor = .labelColor
        button.isBordered = false
        button.bezelStyle = .inline
        button.target = context.coordinator
        button.action = #selector(Coordinator.sharePressed(_:))
        button.toolTip = "Share"
        context.coordinator.anchorButton = button
        return button
    }

    func updateNSView(_ nsView: ShareAnchorButton, context: Context) {
        context.coordinator.fileURL = fileURL
        context.coordinator.anchorButton = nsView
    }

    final class Coordinator: NSObject {
        var fileURL: URL
        weak var anchorButton: ShareAnchorButton?

        init(fileURL: URL) {
            self.fileURL = fileURL
        }

        @objc func sharePressed(_ sender: NSButton) {
            let anchor = anchorButton ?? sender
            ShelfSharing.presentSharePicker(for: fileURL, relativeTo: anchor)
        }
    }
}

/// Anchors `NSSharingServicePicker` to real button bounds on a non-activating panel.
final class ShareAnchorButton: NSButton {}