import AppKit
import SwiftUI
import UniformTypeIdentifiers


// MARK: - Peek

struct PeekContent: View {
    var body: some View {
        let model = IslandModel.shared
        VStack(spacing: 0) {
            if model.style != .floating { Color.clear.frame(height: model.geometry.barHeight) }
            Group {
                if model.peek == .privacy { PrivacyPeekRow() }
                else if let notice = LiveCenter.shared.visible { NoticeRow(notice: notice) }
                else if model.peek == .device { DevicePeekRow() }
                else if model.peek == .activity, let a = LiveCenter.shared.activities.first { ActivityRow(activity: a, compact: true) }
                else if model.peek == .shelf { ShelfPeekRow() }
                else if model.peek == .drop { DropPeekRow() }
                else { TrackPeekRow() }
            }
            .padding(.horizontal, Space.xl + model.flare)
            .frame(height: 60)
        }
        .foregroundStyle(Ink.primary)
    }
}

struct TrackPeekRow: View {
    var body: some View {
        let media = MediaModel.shared
        HStack(spacing: Space.m) {
            ArtworkView(image: media.artwork, appIcon: media.appIcon, size: 38, radius: 9, badge: false, glow: true)
            VStack(alignment: .leading, spacing: 1) {
                Text(media.displayTitle).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(media.displayArtist).font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Waveform(playing: media.playing, color: media.accent).frame(width: 20, height: 16)
        }
    }
}

struct NoticeRow: View {
    let notice: LiveNotice
    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: notice.symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(notice.tint)
                .frame(width: 36, height: 36).background(Circle().fill(notice.tint.opacity(0.18)))
            VStack(alignment: .leading, spacing: 1) {
                Text(notice.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(notice.detail).font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            if notice.kind == "alarm" {
                Button("Stop") { LiveCenter.shared.stopAlarm() }.buttonStyle(ChipButtonStyle(prominent: true, tint: Ink.alarm))
            }
        }
    }
}

struct PrivacyPeekRow: View {
    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: "eye.slash.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.primary)
                .frame(width: 36, height: 36).background(Circle().fill(Ink.fill))
            VStack(alignment: .leading, spacing: 1) {
                Text(Activities.shared.privacy ? "Privacy on" : "Privacy off").font(.system(size: 13, weight: .semibold))
                Text(PrivacyGuard.shared.reason.map { "\($0) · titles and notes hidden" } ?? "Titles and notes hidden")
                    .font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1)
            }
            Spacer()
        }
    }
}

struct ShelfPeekRow: View {
    var body: some View {
        let files = Activities.shared.files
        HStack(spacing: Space.m) {
            if let last = files.last { FileIcon(url: last, size: 32) }
            VStack(alignment: .leading, spacing: 1) {
                Text("Added to Shelf").font(.system(size: 13, weight: .semibold))
                Text(files.last?.lastPathComponent ?? "").font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1)
            }
            Spacer()
        }
    }
}

struct ActivityRow: View {
    let activity: LiveActivity
    var compact = false
    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: activity.symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.focus)
                .frame(width: 36, height: 36).background(Circle().fill(Ink.focus.opacity(0.16)))
                .overlay(alignment: .bottomTrailing) {
                    if activity.source == .iphone {
                        Image(systemName: "iphone").font(.system(size: 8, weight: .bold)).foregroundStyle(Ink.primary)
                            .frame(width: 15, height: 15).background(Circle().fill(Color(white: 0.2))).offset(x: 3, y: 3)
                    }
                }
            VStack(alignment: .leading, spacing: 1) {
                Text(activity.app).font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.tertiary).lineLimit(1)
                Text(activity.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                if !activity.detail.isEmpty && !compact {
                    Text(activity.detail).font(.system(size: 12)).foregroundStyle(Ink.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let p = activity.progress {
                ProgressRing(progress: p, tint: Ink.focus, lineWidth: 3).frame(width: 24, height: 24)
            } else {
                Text(activity.shortValue).font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Ink.focus)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { if activity.source == .iphone { IPhoneActivityBridge.shared.openIPhoneMirroring() } }
    }
}

