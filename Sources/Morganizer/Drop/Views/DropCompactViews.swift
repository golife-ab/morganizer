import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Compact and peek

struct DropCompactLeading: View {
    var body: some View {
        let m = DropModel.shared
        if m.link != nil && m.activeTransfer == nil {
            Image(systemName: "qrcode").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Ink.drop)
        } else if let t = m.activeTransfer {
            ZStack {
                ProgressRing(progress: t.phase == .sending ? t.progress : 0, tint: Ink.drop, lineWidth: 2.2)
                Image(systemName: "arrow.up").font(.system(size: 6.5, weight: .black)).foregroundStyle(Ink.drop)
            }
            .frame(width: 15, height: 15)
            .symbolEffect(.pulse, options: .repeating, isActive: t.phase == .waiting || t.phase == .connecting)
        }
    }
}

struct DropCompactTrailing: View {
    var body: some View {
        let m = DropModel.shared
        if let t = m.activeTransfer {
            switch t.phase {
            case .sending:
                Text("\(Int((t.progress * 100).rounded(.down)))%").font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(Ink.drop).contentTransition(.numericText())
            default:
                Image(systemName: "ellipsis").font(.system(size: 11, weight: .bold)).foregroundStyle(Ink.secondary)
                    .symbolEffect(.variableColor.iterative, options: .repeating)
            }
        } else if let l = m.link {
            Text(l.downloads > 0 ? "\(l.downloads)↓" : "Link").font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.drop)
        }
    }
}

struct DropPeekRow: View {
    var body: some View {
        let p = DropModel.shared.peek
        HStack(spacing: Space.m) {
            Image(systemName: p?.symbol ?? "paperplane.fill").font(.system(size: 15, weight: .semibold)).foregroundStyle(p?.tint ?? Ink.drop)
                .frame(width: 36, height: 36).background(Circle().fill((p?.tint ?? Ink.drop).opacity(0.18)))
            VStack(alignment: .leading, spacing: 1) {
                Text(p?.title ?? "Drop").font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(p?.detail ?? "").font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }
}

