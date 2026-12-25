import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Drag targets

/// While files are dragged over the island: keep them on the Shelf, or send
/// them with Drop. The half under the pointer lights up.
struct DragTargets: View {
    var body: some View {
        let zone = IslandModel.shared.dragZone
        HStack(spacing: 10) {
            target(.shelf, symbol: "tray.and.arrow.down.fill", title: "Shelf", detail: "Keep it handy", active: zone == .shelf)
            target(.drop, symbol: "paperplane.fill", title: "Drop", detail: "Send to a PC or phone", active: zone == .drop)
        }
        .animation(Motion.pick(Motion.snappy), value: zone)
    }

    private func target(_ z: DragZone, symbol: String, title: String, detail: String, active: Bool) -> some View {
        let tint = z == .drop ? Ink.drop : Color.white
        return VStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 21, weight: .semibold)).foregroundStyle(active ? tint : Ink.secondary)
                .symbolEffect(.bounce, value: active)
            Text(title).font(.system(size: 13, weight: .semibold))
            Text(detail).font(.system(size: 11)).foregroundStyle(Ink.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(active ? tint.opacity(z == .drop ? 0.14 : 0.08) : Color.white.opacity(0.025)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(active ? tint.opacity(0.7) : Color.white.opacity(0.14), style: StrokeStyle(lineWidth: active ? 1.5 : 1, dash: active ? [] : [5, 4])))
        .scaleEffect(active ? 1 : 0.97)
    }
}

/// Routes a drop on the island to the Shelf or to Drop by which half the
/// pointer is over.
struct IslandDropDelegate: DropDelegate {
    var width: CGFloat

    func validateDrop(info: DropInfo) -> Bool { info.hasItemsConforming(to: DroppedFiles.types) }

    func dropEntered(info: DropInfo) {
        let model = IslandModel.shared
        model.dropTargeted = true
        if P.drop {
            model.dragZone = zone(info)
            DropModel.shared.beginDiscovery()
            IslandController.shared?.expand(pinned: false)
        } else {
            IslandController.shared?.open(.shelf, pinned: false)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        let z = zone(info)
        if IslandModel.shared.dragZone != z { IslandModel.shared.dragZone = z; haptic() }
        return DropProposal(operation: .copy)
    }

    func dropExited(info: DropInfo) {
        IslandModel.shared.dropTargeted = false
        if P.drop { DropModel.shared.endDiscovery() }
    }

    func performDrop(info: DropInfo) -> Bool {
        let model = IslandModel.shared
        let toDrop = P.drop && model.dragZone == .drop
        model.dropTargeted = false
        if P.drop { DropModel.shared.endDiscovery() }
        let providers = info.itemProviders(for: DroppedFiles.types), drag = NSPasteboard(name: .drag)
        if !toDrop {
            let ok = Activities.shared.accept(providers, pasteboard: drag)
            IslandController.shared?.open(.shelf, pinned: false)
            return ok
        }
        DroppedFiles.read(providers, pasteboard: drag, for: .drop) { urls, lost in
            DropModel.shared.stage(urls)
            if lost > 0 { DropModel.shared.lastError = "Something you dropped couldn't be read. Try dragging the saved file." }
        }
        IslandController.shared?.open(.drop, pinned: true)
        haptic(.levelChange)
        return !providers.isEmpty
    }

    private func zone(_ info: DropInfo) -> DragZone { info.location.x < width / 2 ? .shelf : .drop }
}

