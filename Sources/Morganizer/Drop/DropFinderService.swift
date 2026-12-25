import AppKit
import SwiftUI
import Observation
import CoreBluetooth
import Network
import IOBluetooth
import QuickLookThumbnailing


// MARK: - Finder › Services › "Send with Morganizer Drop"

final class DropServices: NSObject {
    @objc func dropFiles(_ pboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        let urls = (pboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
        guard !urls.isEmpty else { error.pointee = "No files to send." as NSString; return }
        Task { @MainActor in
            guard P.drop else { return }
            DropModel.shared.stage(urls)
            IslandController.shared?.open(.drop, pinned: true)
        }
    }
}
