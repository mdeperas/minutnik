import Foundation
import Observation

@MainActor
@Observable
final class SessionModel {
    static let finishedTitle = "Koniec sesji"
    static let activeTickInterval: TimeInterval = 0.25
    static let inactiveTickInterval: TimeInterval = 1

    private(set) var player: SessionPlayer
    private(set) var now: Date
    let setName: String
    private let set: ExerciseSet
    private let clock: SessionClock
    private let signals: SignalPlayer
    private let notifier: PhaseNotifier
    private let haptics: HapticPlayer
    private var lastBeat: HapticBeat?
    private let figures: FigureCatalog?
    private var pausedByInterruption = false
    private var lastStep: Int?
    private let music: MusicPlayer?
    let musicTrack: MusicTrack
    private(set) var musicMuted = false
    private var isSceneActive = true
    private var musicVolume: Float = 0

    init(set: ExerciseSet, clock: SessionClock, signals: SignalPlayer, notifier: PhaseNotifier, audioEvents: AudioSessionEvents, haptics: HapticPlayer, figures: FigureCatalog? = nil,
         music: MusicPlayer? = nil, musicTrack: MusicTrack = .none) {
        self.music = music
        self.musicTrack = musicTrack
        self.player = SessionPlayer(set: set)
        self.setName = set.name
        self.set = set
        self.clock = clock
        self.signals = signals
        self.notifier = notifier
        self.haptics = haptics
        self.figures = figures
        self.now = clock.now
        audioEvents.onEvent { [weak self] event in self?.handle(event) }
    }

    var remainingInPhase: TimeInterval { player.remainingInPhase(now: now) }
    var remainingInSession: TimeInterval { player.remainingInSession(now: now) }

    var currentStep: Int? { Self.step(of: player.state) }

    var isInProgress: Bool { currentStep != nil }

    var allowsLeaving: Bool { player.state == .ready }

    private var shownStep: Int? { currentStep ?? lastStep }

    var currentPhaseName: String? { currentStep.flatMap(phaseName) }

    var shownPhaseName: String? { shownStep.flatMap(phaseName) }

    var currentPreview: GroupPreview? {
        guard let step = currentStep, player.steps[step].isPreview else { return nil }
        return GroupPreview(groupIndex: player.steps[step].groupIndex, in: set)
    }

    var upcomingGroup: GroupPreview? {
        currentStep.flatMap(player.upcomingGroup).map { GroupPreview(groupIndex: $0, in: set) }
    }

    var currentGroupPosition: String? {
        shownStep.flatMap { PhaseText.groupPosition(player.steps[$0].groupIndex, in: set) }
    }

    var carousel: GroupCarousel? { currentStep.map { GroupCarousel(steps: player.steps, at: $0) } }

    var currentPhaseDuration: TimeInterval? { currentStep.map { player.steps[$0].duration } }

    var currentBreath: BoxBreath? {
        guard let duration = currentPhaseDuration, let phase = currentPhaseName, PhaseKind(phaseName: phase) == .relaxation else { return nil }
        return BoxBreath(elapsed: duration - remainingInPhase)
    }

    var hapticBeat: HapticBeat? {
        guard let step = currentStep, let duration = currentPhaseDuration else { return nil }
        let breathes = phaseName(step).map { PhaseKind(phaseName: $0) == .relaxation } ?? false
        return HapticBeat.at(step: step, breathes: breathes, countsDown: player.countsDown(beforeLeaving: step), remaining: remainingInPhase, duration: duration)
    }

    var currentGroupName: String? { shownStep.map { set.groups[player.steps[$0].groupIndex].name } }

    var currentFigureKind: PhaseKind { currentPhaseName.map(PhaseKind.init) ?? .tension }

    var currentFigureName: String? {
        guard currentStep != nil, let group = currentGroupName else { return nil }
        return figures?.assetName(group: group, kind: currentFigureKind)
    }

    var currentInstructions: [PhaseLine] {
        guard let step = shownStep.map({ player.steps[$0] }) else { return [] }
        return PhaseText.lines(set.groups[step.groupIndex].phases[step.phaseIndex ?? 0].instructions)
    }

    func start() { perform(playsNow: true) { $0.start(now: $1) } }
    func pause() { perform { $0.pause(now: $1) } }
    func resume() { perform { $0.resume(now: $1) } }
    func pausePreview() { if currentPreview != nil { pause() } }
    func goTo(group: Int) { perform(playsNow: true) { $0.goTo(group: group, now: $1) } }
    func move(_ move: CarouselMove) { if let group = carousel?.target(of: move) { goTo(group: group) } }
    func stop() { perform { $0.stop(now: $1) } }
    func tick() { perform(replans: false) { $0.tick(now: $1) } }

    func sceneChanged(isActive: Bool) {
        guard isActive != isSceneActive else { return }
        isSceneActive = isActive
        guard Self.isRunning(player.state) else { return }
        startTicking()
        if isActive { signals.restoreIfSilent() }
    }

    private func startTicking() {
        clock.startTicking(every: isSceneActive ? Self.activeTickInterval : Self.inactiveTickInterval) { [weak self] in self?.tick() }
    }

    var hasMusic: Bool { musicTrack != .none && music != nil }

    func toggleMusic() {
        musicMuted.toggle()
        followMusic()
    }

    private func followMusic() {
        let target = musicTrack.volume(muted: musicMuted, state: player.state)
        guard target != musicVolume, let music else { return }
        musicVolume = target
        if target == 0 {
            music.pause()
        } else {
            music.fade(to: target, over: MusicTrack.fadeSeconds)
        }
    }

    private func handle(_ event: AudioSessionEvent) {
        Log.sound.notice("zdarzenie audio: \(String(describing: event), privacy: .public)")
        switch event {
        case .interruptionBegan:
            guard Self.isRunning(player.state) else { return }
            perform(audioTakenBySystem: true) { $0.pause(now: $1) }
            pausedByInterruption = true
        case .interruptionEnded(let shouldResume):
            if pausedByInterruption { shouldResume ? resume() : signals.endSession() }
            pausedByInterruption = false
        case .outputLost:
            pausedByInterruption = false
            if Self.isRunning(player.state) { pause() }
        }
    }

    private func perform(playsNow: Bool = false, replans: Bool = true, audioTakenBySystem: Bool = false, _ action: (inout SessionPlayer, Date) -> [PlayerEvent]) {
        let before = player.state
        now = clock.now
        let events = action(&player, now)
        if let step = Self.step(of: player.state) { lastStep = step }
        playHaptics(after: before)
        guard player.state != before else { return }
        pausedByInterruption = false
        switch player.state {
        case .running:
            let wasRunning = Self.isRunning(before)
            if replans || !wasRunning {
                signals.plan(signalNow(after: events, playsNow: playsNow) + upcomingSignals())
                notifier.replace(with: alerts())
            }
            if before == .ready, let file = musicTrack.fileName { music?.play(file) }
            if !wasRunning { startTicking() }
        case .finished:
            if playsNow { signals.plan([ScheduledSignal(at: now, signal: .sessionFinished)]) }
            endSession()
        case .stopped:
            signals.cancelPlan()
            notifier.cancelAll()
            endSession()
        case .paused, .ready:
            signals.cancelPlan()
            if !audioTakenBySystem { signals.endSession() }
            notifier.cancelAll()
            clock.stopTicking()
        }
        followMusic()
        Log.session.notice("stan: \(String(describing: self.player.state), privacy: .public)")
    }

    private func playHaptics(after before: PlayerState) {
        let beat = hapticBeat
        defer { lastBeat = beat }
        guard isSceneActive else { return }
        if player.state == .finished, before != .finished { return haptics.play(.sessionFinished) }
        if let cue = HapticBeat.cue(from: lastBeat, to: beat) { haptics.play(cue) }
    }

    private func endSession() {
        if musicTrack != .none {
            music?.stop()
            musicVolume = 0
        }
        signals.endSession()
        clock.stopTicking()
    }

    private static func step(of state: PlayerState) -> Int? {
        switch state {
        case .running(let step, _), .paused(let step, _): step
        case .ready, .finished, .stopped: nil
        }
    }

    private static func isRunning(_ state: PlayerState) -> Bool {
        if case .running = state { return true }
        return false
    }

    private func signalNow(after events: [PlayerEvent], playsNow: Bool) -> [ScheduledSignal] {
        guard playsNow, case .phaseStarted(let step, _) = events.last else { return [] }
        return [ScheduledSignal(at: now, signal: signal(enteringStep: step))]
    }

    static let countdownSeconds: [TimeInterval] = [3, 2, 1]

    private func upcomingSignals() -> [ScheduledSignal] {
        player.upcomingPhaseEnds().flatMap { end in
            let countdown = Self.countdownSeconds
                .filter { player.countsDown(beforeLeaving: end.step) && $0 < player.steps[end.step].duration }
                .map { end.at.addingTimeInterval(-$0) }
                .filter { $0 > now }
                .map { ScheduledSignal(at: $0, signal: .countdown) }
            return countdown + [ScheduledSignal(at: end.at, signal: signal(enteringStep: end.step + 1))]
        }
    }

    private func phaseName(_ step: Int) -> String? {
        let current = player.steps[step]
        return current.phaseIndex.map { set.groups[current.groupIndex].phases[$0].name }
    }

    private func signal(enteringStep step: Int) -> Signal {
        guard step < player.steps.count else { return .sessionFinished }
        return player.steps[step].phaseIndex.map { .phaseStarted(phaseIndex: $0) } ?? .groupPreview
    }

    private func alerts() -> [PhaseAlert] {
        player.upcomingPhaseEnds().compactMap { end in
            guard !player.steps[end.step].isPreview else { return nil }
            let next = end.step + 1
            guard next < player.steps.count else { return PhaseAlert(at: end.at, title: Self.finishedTitle) }
            let title = phaseName(next) ?? GroupPreview(groupIndex: player.steps[next].groupIndex, in: set).alertTitle
            return PhaseAlert(at: end.at, title: title)
        }
    }
}
