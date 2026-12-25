import AppKit
import SwiftUI
import Observation


// MARK: - Island

/// How the island is drawn.
enum IslandStyle: String, CaseIterable, Identifiable {
    /// Pure black, flush with the top and flared like the hardware notch.
    case notch
    /// Black at rest; opens into a Liquid Glass card.
    case glass
    /// A floating capsule just below the top edge, glass throughout.
    case floating
    var id: String { rawValue }
    var title: String {
        switch self {
        case .notch: return "Notch"
        case .glass: return "Liquid Glass"
        case .floating: return "Floating"
        }
    }
    var detail: String {
        switch self {
        case .notch: return "Black and flush, like the camera housing."
        case .glass: return "Black at rest, glass when open."
        case .floating: return "A glass capsule that hovers below the edge."
        }
    }
}

enum IslandTab: String, CaseIterable, Identifiable {
    case media, today, focus, spaces, shelf, drop, recent, devices, help
    var id: String { rawValue }
    /// Tabs shown in the tab bar. Devices opens from the battery button, help from the ?.
    static var bar: [IslandTab] {
        allCases.filter {
            switch $0 {
            case .spaces: return P.spaces
            case .drop: return P.drop
            case .recent: return P.undo
            case .devices, .help: return false
            default: return true
            }
        }
    }
    var title: String {
        switch self {
        case .media: return "Now Playing"
        case .today: return "Today"
        case .focus: return "Focus"
        case .spaces: return "Desktops"
        case .shelf: return "Shelf"
        case .drop: return "Drop"
        case .recent: return "Undo"
        case .devices: return "Devices"
        case .help: return "Shortcuts"
        }
    }
    var symbol: String {
        switch self {
        case .media: return "play.fill"
        case .today: return "calendar"
        case .focus: return "timer"
        case .spaces: return "square.grid.2x2.fill"
        case .shelf: return "tray.full.fill"
        case .drop: return "paperplane.fill"
        case .recent: return "arrow.uturn.backward"
        case .devices: return "headphones"
        case .help: return "questionmark"
        }
    }
}

enum IslandMode: Equatable { case compact, peek, expanded }
enum HUDKind: Equatable { case volume, brightness, battery }
enum PeekKind: Equatable { case track, shelf, device, privacy, activity, drop }
enum CompactKind: Equatable { case idle, privacy, alarm, hud, drop, activity, timer, media, meeting, task, shelf }
enum DragZone: Equatable { case shelf, drop }

struct IslandGeometry: Equatable {
    var hasNotch = false
    var notchWidth: CGFloat = 0
    var barHeight: CGFloat = 24
    /// Width of the "body" between the flares: the hardware notch, or a
    /// virtual notch of the same proportions on Macs without one.
    var baseWidth: CGFloat { hasNotch ? notchWidth : 180 }
}

/// Spacing scale (points). Everything in the island sits on this grid.
enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 20
    static let cardTop: CGFloat = 10    // gap between the tab bar and the card
}

@MainActor @Observable
final class IslandModel {
    static let shared = IslandModel()

    var mode: IslandMode = .compact
    var pinned = false
    var tab: IslandTab = .media
    var hovering = false
    var geometry = IslandGeometry()
    var style: IslandStyle = P.style
    /// The smaller size, for people who find the open island a lot.
    var compact = P.compactIsland
    /// Space either side of what's in the open island.
    var cardInset: CGFloat { compact ? 14 : 20 }
    /// The Spaces tab makes the tab bar one icon longer.
    private var expandedWidth: CGFloat { (compact ? 432 : 500) + (P.spaces ? 28 : 0) }
    var hud: HUDKind?
    var hudValue: Double = 0
    var hudCharging = false
    var peek: PeekKind?
    var dropTargeted = false
    var dragZone: DragZone = .drop
    var nudge: CGFloat = 0           // horizontal swipe feedback
    var tabForward = true
    @ObservationIgnored var userChoseTab = false

    @ObservationIgnored private var hudWork: DispatchWorkItem?
    @ObservationIgnored private var peekWork: DispatchWorkItem?

    var flare: CGFloat { style == .floating ? 0 : 7 }

    /// What the island is actually showing. Notices, devices and new songs
    /// "peek" out of the compact island without being asked.
    var displayMode: IslandMode {
        if mode == .expanded { return .expanded }
        if peek == .privacy { return .peek }
        if Activities.shared.privacy { return .compact }
        if peek != nil || LiveCenter.shared.visible != nil { return .peek }
        return .compact
    }

    var compactKind: CompactKind {
        let a = Activities.shared
        if a.privacy { return .privacy }
        if LiveCenter.shared.alarmRinging { return .alarm }
        if hud != nil { return .hud }
        if DropModel.shared.activeTransfer != nil || DropModel.shared.link != nil { return .drop }
        if LiveCenter.shared.activities.first != nil { return .activity }
        if a.hasTimer { return .timer }
        if MediaModel.shared.active && MediaModel.shared.playing { return .media }
        if P.idleMeeting && CalendarModel.shared.minutesAway != nil { return .meeting }
        if a.taskPinned && !a.task.isEmpty { return .task }
        if !a.files.isEmpty { return .shelf }
        return .idle
    }

    func wing(for kind: CompactKind) -> CGFloat {
        switch kind {
        case .idle: return 0
        case .privacy: return geometry.hasNotch ? 30 : 0
        case .media, .shelf: return 36
        case .meeting: return 52
        case .alarm: return 42
        case .hud: return 60
        case .timer, .drop: return 58
        case .activity: return 64
        case .task: return geometry.hasNotch ? 118 : 36
        }
    }

    var expandedContentHeight: CGFloat {
        if dropTargeted && P.drop { return 104 }
        if Activities.shared.privacy && [.today, .recent, .spaces].contains(tab) { return 92 }
        switch tab {
        case .media: return MediaModel.shared.active ? (compact ? 116 : 138) + (SecondPlayer.shared.shown == nil ? 0 : (compact ? 43 : 48)) : 72
        case .today: return TodayLayout.height
        case .focus: return Activities.shared.hasTimer ? 104 : 88
        case .spaces: return SpacesModel.shared.cardHeight
        case .shelf: return Activities.shared.files.isEmpty ? 100 : 128
        case .drop: return DropModel.shared.cardHeight
        case .recent: return RecentCard.height
        case .devices: return DevicesModel.shared.cardHeight
        case .help: return Help.height
        }
    }

    /// Distance from the top of the screen to the top of the island.
    var topInset: CGFloat {
        guard style == .floating else { return 0 }
        return displayMode == .compact ? 3 : geometry.barHeight + 6
    }

    var headerInBar: Bool { !geometry.hasNotch && style != .floating }

    /// From the top of the open island to the bottom of its header.
    var expandedTop: CGFloat { style == .floating ? 44 : (headerInBar ? max(geometry.barHeight, 36) : geometry.barHeight + 36) }

    var targetSize: CGSize {
        let g = geometry, f = flare
        switch displayMode {
        case .compact:
            let w = g.baseWidth + wing(for: compactKind) * 2
            let h = style == .floating ? g.barHeight - 6 : g.barHeight
            return CGSize(width: w + f * 2, height: h)
        case .peek:
            let top = style == .floating ? 0 : g.barHeight
            return CGSize(width: (compact ? max(g.baseWidth + 120, 320) : max(g.baseWidth + 160, 372)) + f * 2, height: top + 60)
        case .expanded:
            let top = expandedTop
            return CGSize(width: expandedWidth + f * 2, height: top + Space.cardTop + expandedContentHeight + (Tips.shared.current == nil ? 0 : Tips.height) + Space.l + 2)
        }
    }

    var cornerRadius: CGFloat {
        switch displayMode {
        case .compact: return style == .floating ? (geometry.barHeight - 6) / 2 : min(12, geometry.barHeight / 2)
        case .peek: return style == .floating ? 26 : 24
        case .expanded: return 32
        }
    }

    /// The tab that best matches what's happening right now.
    var relevantTab: IslandTab {
        if LiveCenter.shared.alarmRinging || !LiveCenter.shared.activities.isEmpty { return .today }
        if let start = CalendarModel.shared.start, start.timeIntervalSinceNow < 600, (CalendarModel.shared.end ?? start) > Date() { return .today }
        if Activities.shared.hasTimer && !MediaModel.shared.playing { return .focus }
        if MediaModel.shared.playing { return .media }
        if Activities.shared.hasTimer { return .focus }
        return tab == .devices || tab == .help ? .media : tab
    }

    // MARK: transient states

    func showHUD(_ kind: HUDKind, value: Double, charging: Bool = false, seconds: Double = 1.6) {
        guard mode != .expanded, !Activities.shared.privacy else { return }
        let animate = hud != kind
        if animate { withAnimation(Motion.pick(Motion.morph)) { hud = kind } }
        hudValue = value; hudCharging = charging
        hudWork?.cancel()
        let work = DispatchWorkItem { withAnimation(Motion.pick(Motion.shrink)) { IslandModel.shared.hud = nil } }
        hudWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    func showPeek(_ kind: PeekKind, seconds: Double = 3.2) {
        guard mode != .expanded, !hovering else { return }
        if kind != .privacy && Activities.shared.privacy { return }
        withAnimation(Motion.pick(Motion.grow)) { peek = kind }
        peekWork?.cancel()
        let work = DispatchWorkItem { withAnimation(Motion.pick(Motion.shrink)) { IslandModel.shared.peek = nil } }
        peekWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    func clearPeek() { peekWork?.cancel(); peek = nil }

    func select(_ newTab: IslandTab) {
        guard newTab != tab else { return }
        let all = IslandTab.allCases
        tabForward = (all.firstIndex(of: newTab) ?? 0) > (all.firstIndex(of: tab) ?? 0)
        userChoseTab = true
        withAnimation(Motion.pick(Motion.morph)) { tab = newTab }
    }

    func setStyle(_ newStyle: IslandStyle) {
        P.set(newStyle.rawValue, "islandStyle")
        withAnimation(Motion.pick(Motion.morph)) { style = newStyle }
    }
}

