import Foundation

@MainActor
final class SystemClock: SessionClock {
    private var timer: Timer?

    var now: Date { Date() }

    func startTicking(every interval: TimeInterval, _ onTick: @escaping @MainActor @Sendable () -> Void) {
        stopTicking()
        let timer = Timer(timeInterval: interval, repeats: true) { _ in
            MainActor.assumeIsolated { onTick() }
        }
        timer.tolerance = interval / 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stopTicking() {
        timer?.invalidate()
        timer = nil
    }
}
