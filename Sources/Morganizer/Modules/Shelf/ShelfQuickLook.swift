import AppKit
import Quartz

/// Presents Quick Look previews for shelf file URLs via `QLPreviewPanel`.
final class ShelfQuickLookPresenter: NSObject, QLPreviewPanelDataSource {
    private var previewURL: URL?

    func preview(url: URL) {
        previewURL = url
        guard let panel = QLPreviewPanel.shared() else {
            NSWorkspace.shared.activateFileViewerSelecting([url])
            return
        }
        panel.dataSource = self
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        previewURL = nil
        QLPreviewPanel.shared()?.orderOut(nil)
    }

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        previewURL == nil ? 0 : 1
    }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        previewURL as QLPreviewItem?
    }
}

enum ShelfWorkspacePreview {
    static func reveal(url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}