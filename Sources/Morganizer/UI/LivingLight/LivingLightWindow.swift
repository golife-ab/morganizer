import AppKit
import IOKit
import Metal
import QuartzCore
import SwiftUI


// MARK: - Window

final class LightPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class LivingLight: NSObject {
    static let shared = LivingLight()

    private var renderer: LightRenderer?
    private var preparing = false
    private var panel: LightPanel?
    private var strips: [CAMetalLayer] = []
    private var link: CADisplayLink?
    private var started: CFTimeInterval?
    private var reaction: LightScore.Reaction?
    private var base = LightUniforms()
    private(set) var coveredAt: Date?
    /// Frames drawn in the last reaction, for tests and debug snapshots.
    private(set) var frames = 0
    private var run = 0
    private var onArrival: (@MainActor () -> Void)?
    private var awake: NSObjectProtocol?

    static let stripDepth: CGFloat = 112

    static var gentle: Bool { Motion.reduceMotion }

    /// Compiles the shader off the main thread so the first reaction is instant.
    func prepare() {
        guard P.livingLight, renderer == nil, !preparing else { return }
        preparing = true
        DispatchQueue.global(qos: .utility).async {
            let r = LightRenderer()
            DispatchQueue.main.async { MainActor.assumeIsolated { LivingLight.shared.renderer = r; LivingLight.shared.preparing = false } }
        }
    }

    // MARK: reactions

    /// Shows the charger going in or out. `showBattery` runs as the light
    /// reaches the island, or right away when there's no light to wait for.
    func powerChanged(plugged: Bool, showBattery: @escaping @MainActor () -> Void) {
        guard P.livingLightPower, let c = IslandController.shared, !c.quietForLight, coveredAt == nil else { showBattery(); return }
        let r: LightScore.Reaction = Self.gentle ? .glow(warm: !plugged) : (plugged ? .plugIn : .unplug)
        if play(r), r == .plugIn { onArrival = showBattery } else { showBattery() }
    }

    /// A soft breath of light around the island: headphones connected, or the battery is low.
    func moment(warm: Bool) {
        guard P.livingLightMoments, let c = IslandController.shared, !c.quietForLight, coveredAt == nil, panel == nil, !LockCards.isLocked else { return }
        play(.glow(warm: warm))
    }

    /// Puts the veil up while nobody can see the desktop.
    func cover() {
        guard P.livingLightWake, !Self.gentle, coveredAt == nil, renderer != nil,
              let c = IslandController.shared else { return }
        finish()
        makePanel(on: c.lightScreen).backgroundColor = .black
        panel?.orderFrontRegardless()
        coveredAt = Date()
    }

    /// Lifts it. Safe to call at any time.
    func uncover() {
        guard coveredAt != nil else { return }
        coveredAt = nil
        guard P.livingLightWake, !Self.gentle, play(.wake(nextWake())) else { finish(); return }
    }

    /// The veil must never outlive the lock screen, even if macOS skips a
    /// notification. Called on wake and whenever the pointer moves.
    func failsafe() {
        guard let since = coveredAt, Date().timeIntervalSince(since) > 1, !LockCards.isLocked else { return }
        // The touch that wakes the Mac arrives before the screen lights up;
        // lifting now would play the veil in the dark.
        if let c = IslandController.shared, CGDisplayIsAsleep(IslandController.displayID(c.lightScreen)) != 0 { return }
        uncover()
    }

    /// The chosen wake animation, or the next one round when they take turns.
    private func nextWake() -> WakeStyle {
        if let picked = WakeStyle(rawValue: P.wakeStyle) { return picked }
        let turn = UserDefaults.standard.integer(forKey: "wakeTurn")
        UserDefaults.standard.set((turn + 1) % WakeStyle.allCases.count, forKey: "wakeTurn")
        return WakeStyle.allCases[abs(turn) % WakeStyle.allCases.count]
    }

    func previewPower() {
        guard renderer != nil else { prepare(); return }
        if Self.gentle { play(.glow(warm: false)); return }
        guard play(.plugIn) else { return }
        let level = Double(SystemModel.shared.batteryLevel) / 100
        onArrival = { IslandModel.shared.showHUD(.battery, value: level, charging: true, seconds: 2) }
    }

    /// Dims the screen first, so it looks as it will on wake.
    func previewWake() {
        guard renderer != nil else { prepare(); return }
        guard !Self.gentle, coveredAt == nil, let c = IslandController.shared else { return }
        finish()
        let p = makePanel(on: c.lightScreen)
        p.backgroundColor = .black; p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.25; p.animator().alphaValue = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            MainActor.assumeIsolated {
                let light = LivingLight.shared
                guard light.panel === p, light.coveredAt == nil else { return }
                p.alphaValue = 1
                if !light.play(.wake(light.nextWake())) { light.finish() }
            }
        }
    }

    // MARK: drawing

    @discardableResult
    func play(_ r: LightScore.Reaction) -> Bool {
        guard let renderer, let c = IslandController.shared else { prepare(); return false }
        let screen = c.lightScreen, size = screen.frame.size
        let reuse = r.isWake ? panel : nil                 // keep the cover up until the first frame is ready
        if reuse == nil { finish() } else { stopDrawing() }
        let p = reuse ?? makePanel(on: screen)
        p.setFrame(screen.frame, display: false)
        guard let root = p.contentView?.layer else { finish(); return false }

        // An idle menu bar app gets napped by macOS, which could hold back the first frames.
        awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical], reason: "Living light")
        let pill = c.lightPill
        base = LightUniforms()
        base.W = Float(size.width); base.H = Float(size.height)
        base.pillX = Float(pill.midX - screen.frame.minX); base.pillY = Float(screen.frame.maxY - pill.maxY)
        base.pillW = Float(pill.width); base.pillH = Float(pill.height); base.pillR = Float(min(IslandModel.shared.cornerRadius, pill.height / 2))
        base.side = ChargerSide.current(on: IslandController.displayID(screen)).rawValue

        base.peak = Float(pow(min(max(screen.maximumPotentialExtendedDynamicRangeColorComponentValue, 1), 3), 1 / 2.2))

        // Rects from the top left, in points.
        let d = Self.stripDepth, whole = CGRect(origin: .zero, size: size)
        let top = CGRect(x: 0, y: 0, width: size.width, height: d)
        let left = CGRect(x: 0, y: d, width: d, height: size.height - d)
        let right = CGRect(x: size.width - d, y: d, width: d, height: size.height - d)
        let rects: [CGRect]
        switch r {
        case .wake: rects = [whole]
        case .glow: rects = [top]
        case .plugIn, .unplug: rects = [top] + (base.side != ChargerSide.right.rawValue ? [left] : []) + (base.side != ChargerSide.left.rawValue ? [right] : [])
        }
        let scale = r.isWake ? 1 : screen.backingScaleFactor
        CATransaction.begin(); CATransaction.setDisableActions(true)
        strips = rects.map { rect in
            let l = CAMetalLayer()
            l.device = renderer.device
            l.pixelFormat = LightRenderer.format
            l.colorspace = CGColorSpace(name: CGColorSpace.extendedDisplayP3)
            l.wantsExtendedDynamicRangeContent = base.peak > 1
            l.isOpaque = false
            l.framebufferOnly = true
            l.contentsScale = scale
            l.frame = CGRect(x: rect.minX, y: size.height - rect.maxY, width: rect.width, height: rect.height)
            l.drawableSize = CGSize(width: (rect.width * scale).rounded(), height: (rect.height * scale).rounded())
            root.addSublayer(l)
            return l
        }
        CATransaction.commit()

        reaction = r; started = nil; frames = 0
        p.orderFrontRegardless()
        guard let view = p.contentView else { finish(); return false }
        let dl = view.displayLink(target: self, selector: #selector(tick(_:)))
        dl.add(to: .main, forMode: .common)
        link = dl
        // If the display never asks for frames, don't leave anything on screen.
        run += 1
        let mine = run
        DispatchQueue.main.asyncAfter(deadline: .now() + LightScore.duration(r) + 1) {
            MainActor.assumeIsolated { if LivingLight.shared.run == mine, LivingLight.shared.reaction != nil { LivingLight.shared.finish() } }
        }
        return true
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard let r = reaction, let renderer else { finish(); return }
        let now = link.targetTimestamp
        let begin = started ?? now
        started = begin
        let t = now - begin
        guard t < LightScore.duration(r) else { finish(); return }
        if t >= LightScore.arrival, let arrived = onArrival { onArrival = nil; arrived() }
        // Follow the island as it opens, so the glow keeps to its edge.
        if let pill = IslandController.shared?.lightPill {
            base.pillW += (Float(pill.width) - base.pillW) * 0.2
            base.pillH += (Float(pill.height) - base.pillH) * 0.2
        }
        LightScore.apply(r, at: t, to: &base)
        if r.isWake, IslandController.shared?.fullscreenForLight == true { base.halo = 0 }   // no island to light up
        guard let buffer = renderer.queue.makeCommandBuffer() else { return }
        for layer in strips {
            guard let drawable = layer.nextDrawable() else { continue }
            var u = base
            u.scale = Float(layer.contentsScale)
            u.ox = Float(layer.frame.minX); u.oy = base.H - Float(layer.frame.maxY)
            renderer.encode(u, into: drawable.texture, buffer)
            buffer.present(drawable)
        }
        buffer.commit()
        frames += 1
        // The plain cover can go once a drawn veil is on screen in its place.
        if frames == 3, r.isWake { panel?.backgroundColor = .clear }
    }

    private func makePanel(on screen: NSScreen) -> LightPanel {
        let p = LightPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar                                  // over the menu bar, just under the island
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.animationBehavior = .none
        p.setAccessibilityElement(false)
        p.contentView?.wantsLayer = true
        p.setFrame(screen.frame, display: false)
        panel = p
        return p
    }

    private func stopDrawing() {
        link?.invalidate(); link = nil
        if let awake { ProcessInfo.processInfo.endActivity(awake) }
        awake = nil
        // Cut short before the light arrived: still say what happened.
        if let arrived = onArrival { onArrival = nil; arrived() }
        strips.forEach { $0.removeFromSuperlayer() }; strips = []
        reaction = nil
    }

    /// Takes everything down. Nothing of this is left running.
    func finish() {
        stopDrawing()
        coveredAt = nil
        panel?.orderOut(nil); panel = nil
    }

    var isIdle: Bool { panel == nil && link == nil && strips.isEmpty }
}

