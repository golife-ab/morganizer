import AppKit
import SwiftUI
import UniformTypeIdentifiers


extension DropModel {
    /// Height of the Drop card inside the expanded island.
    var cardHeight: CGFloat {
        if guide != nil { return 194 }
        if link != nil { return 112 }
        if phoneInvite != nil { return 124 }
        let rows = min(transfers.count, 2)
        let picker = !staged.isEmpty || transfers.isEmpty
        var h = CGFloat(rows) * 50
        if !staged.isEmpty { h += 44 }
        if picker { h += 112 }
        let sections = rows + (staged.isEmpty ? 0 : 1) + (picker ? 1 : 0)
        h += CGFloat(max(0, sections - 1)) * Space.s
        if lastError != nil && picker { h += 18 }
        return max(picker ? 96 : 50, min(h, 256))
    }
}

