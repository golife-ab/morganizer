import Foundation

/// Repeating main-run-loop timer that suspends while `LifecycleObserver` is inactive.
final class RepeatingTimer: LifecycleClient {
    private let interval: TimeInterval
    private let handler: () -> Void
    private let pausesWhenInactive: Bool
    private let lifecycle: LifecycleObserver
    private var timer: Timer?
    private var paused = false
    private var invalidated = false

    /// Schedules a repeating timer with tolerance so macOS can coalesce wakeups.
    /// Background timers pause on sleep/lock and fire once when the session resumes.
    static func schedule(
        interval: TimeInterval,
        pausesWhenInactive: Bool = true,
        lifecycle: LifecycleObserver = .shared,
        handler: @escaping () -> Void
    ) -> RepeatingTimer {
        let repeating = RepeatingTimer(
            interval: interval,
            pausesWhenInactive: pausesWhenInactive,
            lifecycle: lifecycle,
            handler: handler
        )
        repeating.start()
        return repeating
    }

    static func tolerance(for interval: TimeInterval) -> TimeInterval {
        min(max(interval * 0.1, 0.05), interval)
    }

    var isValid: Bool { !invalidated }

    private init(
        interval: TimeInterval,
        pausesWhenInactive: Bool,
        lifecycle: LifecycleObserver,
        handler: @escaping () -> Void
    ) {
        self.interval = interval
        self.pausesWhenInactive = pausesWhenInactive
        self.lifecycle = lifecycle
        self.handler = handler
    }

    deinit {
        invalidate()
    }

    func invalidate() {
        guard !invalidated else { return }
        invalidated = true
        paused = false
        disarm()
        lifecycle.removeClient(self)
    }

    func lifecycleDidBecomeInactive() {
        guard pausesWhenInactive, !invalidated, !paused else { return }
        paused = true
        disarm()
    }

    func lifecycleDidBecomeActive() {
        guard !invalidated, paused else { return }
        paused = false
        handler()
        guard !invalidated, !paused else { return }
        arm()
    }

    private func start() {
        lifecycle.addClient(self)
        if pausesWhenInactive, !lifecycle.isActive {
            paused = true
            return
        }
        arm()
    }

    private func arm() {
        guard !invalidated, !paused else { return }
        disarm()
        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.handler()
        }
        timer.tolerance = Self.tolerance(for: interval)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func disarm() {
        timer?.invalidate()
        timer = nil
    }
}
