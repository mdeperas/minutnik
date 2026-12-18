import Foundation

enum Signal: Hashable {
    case phaseStarted(phaseIndex: Int)
    case groupPreview
    case sessionFinished
    case countdown
}

struct ScheduledSignal: Equatable {
    let at: Date
    let signal: Signal
}

struct PhaseAlert: Equatable {
    let at: Date
    let title: String

    func delay(after now: Date) -> TimeInterval? {
        let remaining = at.timeIntervalSince(now)
        return remaining > 0 ? remaining : nil
    }
}

enum HapticCue: Equatable {
    case phaseStarted
    case breath
    case countdown
    case sessionFinished
}

enum AudioSessionEvent: Equatable {
    case interruptionBegan
    case interruptionEnded(shouldResume: Bool)
    case outputLost
}

@MainActor
protocol SessionClock: AnyObject {
    var now: Date { get }
    func startTicking(every interval: TimeInterval, _ onTick: @escaping @MainActor @Sendable () -> Void)
    func stopTicking()
}

@MainActor
protocol SignalPlayer: AnyObject {
    func plan(_ signals: [ScheduledSignal])
    func cancelPlan()
    func endSession()
    func restoreIfSilent()
}

@MainActor
protocol MusicPlayer: AnyObject {
    func play(_ fileName: String)
    func fade(to volume: Float, over seconds: TimeInterval)
    func pause()
    func stop()
}

@MainActor
protocol HapticPlayer: AnyObject {
    func play(_ cue: HapticCue)
}

@MainActor
protocol AudioSessionEvents: AnyObject {
    func onEvent(_ handler: @escaping @MainActor (AudioSessionEvent) -> Void)
}

@MainActor
protocol PhaseNotifier: AnyObject {
    func requestAuthorization() async
    func replace(with alerts: [PhaseAlert])
    func cancelAll()
}
