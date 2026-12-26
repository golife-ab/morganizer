import Foundation

enum RepeatingTimer {
    /// Schedules a repeating main-run-loop timer with tolerance so macOS can coalesce wakeups.
    static func schedule(
        interval: TimeInterval,
        handler: @escaping () -> Void
    ) -> Timer {
        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            handler()
        }
        timer.tolerance = tolerance(for: interval)
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    static func tolerance(for interval: TimeInterval) -> TimeInterval {
        min(max(interval * 0.1, 0.05), interval)
    }
}
