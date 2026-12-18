import XCTest
@testable import Minutnik

@MainActor
final class ManualClock: SessionClock {
    private(set) var now: Date
    private var onTick: (@MainActor @Sendable () -> Void)?
    private(set) var tickInterval: TimeInterval?

    init(now: Date) { self.now = now }

    var isTicking: Bool { onTick != nil }

    func advance(by seconds: TimeInterval) {
        now = now.addingTimeInterval(seconds)
        onTick?()
    }

    func startTicking(every interval: TimeInterval, _ onTick: @escaping @MainActor @Sendable () -> Void) {
        tickInterval = interval
        self.onTick = onTick
    }

    func stopTicking() {
        onTick = nil
        tickInterval = nil
    }
}

@MainActor
final class SessionModelIntegrationTests: XCTestCase {
    private let t0 = Date(timeIntervalSinceReferenceDate: 1_000)
    private var clock: ManualClock!
    private var signals: RecordingSignalPlayer!
    private var notifier: RecordingPhaseNotifier!
    private var audio: RecordingAudioEvents!
    private var model: SessionModel!
    private var haptics: RecordingHapticPlayer!
    private var music: RecordingMusicPlayer!
    private var environment: AppEnvironment!
    private var set: ExerciseSet!
    private static let settingsSuite = "minutnik-tests"

    override func setUp() async throws {
        clock = ManualClock(now: t0)
        signals = RecordingSignalPlayer()
        notifier = RecordingPhaseNotifier()
        audio = RecordingAudioEvents()
        haptics = RecordingHapticPlayer()
        music = RecordingMusicPlayer()
        let settings = UserDefaults(suiteName: Self.settingsSuite)!
        settings.removePersistentDomain(forName: Self.settingsSuite)
        set = ExerciseSet(name: "Test", groups: (1...3).map { group in
            ExerciseGroup(name: "Grupa \(group)", phases: [
                ExercisePhase(name: "Napinanie \(group)", durationSeconds: 10, instructions: nil),
                ExercisePhase(name: "Rozluźnij \(group)", durationSeconds: 50, instructions: nil),
            ])
        })
        environment = AppEnvironment(version: AppVersion(info: [:]), clock: clock, signals: signals, notifier: notifier,
            audioEvents: audio, catalog: .failure(ExerciseCatalogError.missingFile), haptics: haptics,
            figures: try! FigureCatalog(json: Data(#"{"Grupa 1": {"napiecie": "g1-n.svg", "rozluznienie": "g1-r.svg"}}"#.utf8)),
            music: music, settings: settings
        )
        model = environment.makeSession(set)
    }

    private func useMusic(_ track: MusicTrack) {
        environment.musicTrack = track
        model = environment.makeSession(set)
    }

    private func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

    private let tense = Signal.phaseStarted(phaseIndex: 0)
    private let release = Signal.phaseStarted(phaseIndex: 1)

    private func planned(_ entries: [(TimeInterval, Signal)]) -> [ScheduledSignal] {
        entries.map { ScheduledSignal(at: at($0.0), signal: $0.1) }
    }

    private var phaseSignals: [ScheduledSignal] {
        signals.pending.filter { $0.signal != .countdown }
    }

    private var fullPlanFromStart: [ScheduledSignal] {
        planned([(0, tense), (10, release), (60, .groupPreview), (65, tense), (75, release), (125, .groupPreview), (130, tense), (140, release), (190, .sessionFinished)])
    }

    func testLastThreeSecondsOfEveryStepAreCountedDownExceptBeforePreview() {
        model.start()
        let countdown = signals.pending.filter { $0.signal == .countdown }.map(\.at)
        XCTAssertEqual(countdown.prefix(6), [at(7), at(8), at(9), at(62), at(63), at(64)][...])
        XCTAssertEqual(countdown.count, 18)
        clock.advance(by: 8.5)
        model.pause()
        model.resume()
        XCTAssertEqual(signals.pending.first, ScheduledSignal(at: at(9), signal: .countdown))
    }

    func testHapticsTapOnPhaseStartEveryBreathStageAndCountdownButNotOnPauseOrStop() {
        model.start()
        for _ in 0..<60 { clock.advance(by: 1) }
        let breaths = Array(repeating: HapticCue.breath, count: 12)
        let countdown = Array(repeating: HapticCue.countdown, count: 3)
        XCTAssertEqual(haptics.played, [.phaseStarted] + countdown + [.phaseStarted] + breaths + [.phaseStarted])
        let before = haptics.played.count
        model.pause()
        model.resume()
        XCTAssertEqual(haptics.played.count, before)
        model.pause()
        model.move(.next)
        XCTAssertEqual(haptics.played.last, .phaseStarted)
        XCTAssertEqual(haptics.played.count, before + 1)
        model.stop()
        XCTAssertEqual(haptics.played.count, before + 1)
    }

    func testNoHapticsInBackgroundAndNoCatchUpTapAfterReturning() {
        model.start()
        clock.advance(by: 1)
        let before = haptics.played
        model.sceneChanged(isActive: false)
        for _ in 0..<20 { clock.advance(by: 1) }
        XCTAssertEqual(haptics.played, before)
        model.sceneChanged(isActive: true)
        clock.advance(by: 0.5)
        XCTAssertEqual(haptics.played, before)
        clock.advance(by: 4)
        XCTAssertEqual(haptics.played, before + [.breath])
    }

    func testSessionEndTapsSuccessOnce() {
        model.start()
        for _ in 0..<195 { clock.advance(by: 1) }
        XCTAssertEqual(haptics.played.last, .sessionFinished)
        XCTAssertEqual(haptics.played.filter { $0 == .sessionFinished }.count, 1)
    }

    func testFigureFollowsPhaseAndDisappearsForUnmappedGroup() {
        XCTAssertNil(model.currentFigureName)
        model.start()
        XCTAssertEqual(model.currentFigureName, "g1-n")
        clock.advance(by: 10)
        XCTAssertEqual(model.currentFigureName, "g1-r")
        model.move(.next)
        XCTAssertNil(model.currentFigureName)
    }

    func testStartPlansWholeSessionOnAudioTimelineAndTicks() {
        model.start()
        XCTAssertEqual(phaseSignals, fullPlanFromStart)
        XCTAssertEqual(notifier.pending.map(\.at), [10, 60, 75, 125, 140, 190].map(at))
        XCTAssertEqual(notifier.pending.map(\.title).prefix(3), ["Rozluźnij 1", "Następne: Grupa 2", "Rozluźnij 2"][...])
        XCTAssertEqual(notifier.pending.last?.title, SessionModel.finishedTitle)
        XCTAssertTrue(clock.isTicking)
    }

    func testTicksNeitherReplanNorPlaySignals() {
        model.start()
        clock.advance(by: 5)
        clock.advance(by: 5.2)
        clock.advance(by: 75)
        XCTAssertEqual(signals.plans.count, 1)
        XCTAssertEqual(phaseSignals, fullPlanFromStart)
        XCTAssertEqual(model.player.state, .running(step: 4, startedAt: at(75)))
        XCTAssertEqual(model.remainingInPhase, 39.8, accuracy: 0.001)
    }

    func testNaturalEndKeepsPlanAndEndsAudioSessionOnce() {
        model.start()
        for _ in 0..<200 { clock.advance(by: 1) }
        XCTAssertEqual(model.player.state, .finished)
        XCTAssertEqual(signals.plans.count, 1)
        XCTAssertEqual(signals.endedCount, 1)
        XCTAssertFalse(clock.isTicking)
    }

    func testNaturalEndLeavesFinalBannerForSystemToDeliver() {
        model.start()
        let cancelsBeforeEnd = notifier.cancelCount
        clock.advance(by: 190)
        XCTAssertEqual(model.player.state, .finished)
        XCTAssertEqual(notifier.cancelCount, cancelsBeforeEnd)
        XCTAssertEqual(notifier.pending.last, PhaseAlert(at: at(190), title: SessionModel.finishedTitle))
    }

    func testInactiveSceneTicksOncePerSecondAndReturnRestoresFastTicksAndSound() {
        model.start()
        XCTAssertEqual(clock.tickInterval, 0.25)
        model.sceneChanged(isActive: false)
        XCTAssertEqual(clock.tickInterval, 1)
        clock.advance(by: 12)
        XCTAssertEqual(model.player.state, .running(step: 1, startedAt: at(10)))
        XCTAssertEqual(signals.restoreCount, 0)
        model.sceneChanged(isActive: true)
        XCTAssertEqual(clock.tickInterval, 0.25)
        XCTAssertEqual(signals.restoreCount, 1)
        XCTAssertEqual(signals.plans.count, 1)
    }

    func testInactiveSceneDoesNotStartTicksWhilePausedAndResumeUsesSlowPace() {
        model.start()
        model.pause()
        model.sceneChanged(isActive: false)
        XCTAssertFalse(clock.isTicking)
        model.sceneChanged(isActive: true)
        XCTAssertEqual(signals.restoreCount, 0)
        model.sceneChanged(isActive: false)
        model.resume()
        XCTAssertEqual(clock.tickInterval, 1)
    }

    func testPauseCancelsPlanResumeReplansFromNowWithoutSoundNow() {
        model.start()
        clock.advance(by: 4)
        model.pause()
        XCTAssertEqual(phaseSignals, [])
        XCTAssertEqual(notifier.pending, [])
        XCTAssertFalse(clock.isTicking)
        clock.advance(by: 100)
        XCTAssertEqual(model.remainingInPhase, 6, accuracy: 0.001)
        model.resume()
        XCTAssertEqual(phaseSignals, planned([(110, release), (160, .groupPreview), (165, tense), (175, release), (225, .groupPreview), (230, tense), (240, release), (290, .sessionFinished)]))
        XCTAssertEqual(notifier.pending.first?.at, at(110))
        XCTAssertTrue(clock.isTicking)
        XCTAssertEqual(signals.endedCount, 1)
    }

    func testUserPauseReleasesAudioAndMusicAndResumeTakesThemBack() {
        useMusic(.cosmos)
        model.start()
        let plans = signals.plans.count
        model.pause()
        XCTAssertEqual(signals.endedCount, 1)
        XCTAssertEqual(music.calls, ["play kosmos", "fade \(MusicTrack.volume)", "pause"])
        model.resume()
        XCTAssertEqual(signals.plans.count, plans + 1)
        XCTAssertEqual(music.calls.last, "fade \(MusicTrack.volume)")
        XCTAssertEqual(signals.endedCount, 1)
    }

    func testMutedMusicIsPausedSoPausedSessionHoldsNoPlayingAudio() {
        useMusic(.cosmos)
        model.start()
        model.toggleMusic()
        XCTAssertEqual(music.calls.last, "pause")
        model.pause()
        model.toggleMusic()
        XCTAssertEqual(music.calls.filter { $0 == "pause" }.count, 1)
        XCTAssertEqual(signals.endedCount, 1)
        model.resume()
        XCTAssertEqual(music.calls.last, "fade \(MusicTrack.volume)")
    }

    func testInterruptionLeavesAudioSessionToSystemUntilItEndsWithoutResume() {
        model.start()
        audio.emit(.interruptionBegan)
        XCTAssertEqual(model.player.state, .paused(step: 0, elapsed: 0))
        XCTAssertEqual(signals.endedCount, 0)
        audio.emit(.interruptionEnded(shouldResume: false))
        XCTAssertEqual(signals.endedCount, 1)
    }

    func testHeadphonesRemovedReleasesAudio() {
        model.start()
        audio.emit(.outputLost)
        XCTAssertEqual(signals.endedCount, 1)
    }

    func testLaunchCancelsAlertsLeftByKilledSession() {
        model.start()
        XCTAssertFalse(notifier.pending.isEmpty)
        let cancelsBefore = notifier.cancelCount
        environment.cancelAlertsOfKilledSession()
        XCTAssertEqual(notifier.pending, [])
        XCTAssertEqual(notifier.cancelCount, cancelsBefore + 1)
    }

    func testLaunchRemovesLegacyHistoryFileAndToleratesItsAbsence() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("historia.json")
        try Data("[]".utf8).write(to: file)
        try Data("{}".utf8).write(to: folder.appendingPathComponent("inne.json"))
        environment.legacyHistoryFile = file
        environment.removeLegacyHistory()
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        environment.removeLegacyHistory()
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), ["inne.json"])
    }

    func testMoveFollowsCarouselBothWaysWithSignalNowAndStopsAtEnds() {
        model.move(.next)
        XCTAssertEqual(model.player.state, .ready)
        XCTAssertNil(model.carousel)
        model.start()
        XCTAssertEqual(model.carousel?.label, "1 z 3")
        let plans = signals.plans.count
        model.move(.previous)
        XCTAssertEqual(signals.plans.count, plans)
        clock.advance(by: 3)
        model.move(.next)
        XCTAssertEqual(model.player.state, .running(step: 2, startedAt: at(3)))
        XCTAssertEqual(model.carousel?.label, "2 z 3")
        XCTAssertEqual(phaseSignals, planned([(3, .groupPreview), (8, tense), (18, release), (68, .groupPreview), (73, tense), (83, release), (133, .sessionFinished)]))
        XCTAssertEqual(notifier.pending.map(\.title), ["Rozluźnij 2", "Następne: Grupa 3", "Rozluźnij 3", SessionModel.finishedTitle])
        model.move(.next)
        model.move(.next)
        XCTAssertEqual(model.player.state, .running(step: 5, startedAt: at(3)))
        XCTAssertEqual(model.carousel?.label, "3 z 3")
    }

    func testMoveWhilePausedRunsAgainWithPlan() {
        model.start()
        clock.advance(by: 70)
        model.pause()
        clock.advance(by: 30)
        model.move(.previous)
        XCTAssertEqual(model.player.state, .running(step: 0, startedAt: at(100)))
        XCTAssertEqual(phaseSignals.first, ScheduledSignal(at: at(100), signal: tense))
        XCTAssertEqual(notifier.pending.count, 6)
        XCTAssertTrue(clock.isTicking)
    }

    func testStopCancelsPlanAndEndsSessionWithoutSound() {
        model.start()
        clock.advance(by: 2)
        model.stop()
        XCTAssertEqual(model.player.state, .stopped)
        XCTAssertEqual(phaseSignals, [])
        XCTAssertEqual(signals.endedCount, 1)
        XCTAssertEqual(notifier.pending, [])
        XCTAssertFalse(clock.isTicking)
    }

    func testInterruptionPausesAndShouldResumeReplansFromNow() {
        model.start()
        clock.advance(by: 4)
        audio.emit(.interruptionBegan)
        XCTAssertEqual(model.player.state, .paused(step: 0, elapsed: 4))
        XCTAssertEqual(phaseSignals, [])
        clock.advance(by: 30)
        audio.emit(.interruptionEnded(shouldResume: true))
        XCTAssertEqual(model.player.state, .running(step: 0, startedAt: at(30)))
        XCTAssertEqual(phaseSignals.first, ScheduledSignal(at: at(40), signal: release))
    }

    func testInterruptionEndWithoutShouldResumeStaysPaused() {
        model.start()
        audio.emit(.interruptionBegan)
        audio.emit(.interruptionEnded(shouldResume: false))
        XCTAssertEqual(model.player.state, .paused(step: 0, elapsed: 0))
    }

    func testInterruptionDuringUserPauseDoesNotResume() {
        model.start()
        model.pause()
        audio.emit(.interruptionBegan)
        audio.emit(.interruptionEnded(shouldResume: true))
        XCTAssertEqual(model.player.state, .paused(step: 0, elapsed: 0))
    }

    func testUserResumeDuringInterruptionIsNotDoubledByInterruptionEnd() {
        model.start()
        audio.emit(.interruptionBegan)
        clock.advance(by: 5)
        model.resume()
        clock.advance(by: 2)
        model.pause()
        audio.emit(.interruptionEnded(shouldResume: true))
        XCTAssertEqual(model.player.state, .paused(step: 0, elapsed: 2))
    }

    func testHeadphonesRemovedPausesAndStaysPaused() {
        model.start()
        clock.advance(by: 3)
        audio.emit(.outputLost)
        XCTAssertEqual(model.player.state, .paused(step: 0, elapsed: 3))
        XCTAssertEqual(phaseSignals, [])
        XCTAssertFalse(clock.isTicking)
    }

    func testCurrentGroupFollowsPhasesAndStaysAfterStopLikePwa() {
        XCTAssertFalse(model.isInProgress)
        XCTAssertTrue(model.allowsLeaving)
        model.start()
        XCTAssertFalse(model.allowsLeaving)
        XCTAssertEqual(model.currentGroupPosition, "Grupa 1 z 3")
        XCTAssertEqual(model.currentGroupName, "Grupa 1")
        clock.advance(by: 10)
        XCTAssertEqual(model.currentGroupPosition, "Grupa 1 z 3")
        model.pause()
        model.move(.next)
        XCTAssertEqual(model.currentGroupPosition, "Grupa 2 z 3")
        XCTAssertNil(model.currentPhaseName)
        XCTAssertEqual(model.currentPreview?.name, "Grupa 2")
        XCTAssertEqual(model.player.state, .running(step: 2, startedAt: at(10)))
        clock.advance(by: 5)
        XCTAssertEqual(model.currentPhaseName, "Napinanie 2")
        XCTAssertTrue(model.isInProgress)
        model.stop()
        XCTAssertFalse(model.isInProgress)
        XCTAssertEqual(model.currentGroupPosition, "Grupa 2 z 3")
        XCTAssertEqual(model.currentGroupName, "Grupa 2")
        XCTAssertEqual(model.shownPhaseName, "Napinanie 2")
        XCTAssertFalse(model.allowsLeaving)
        XCTAssertNil(model.currentFigureName)
    }

    private func reachPreviewOfGroup2() {
        model.start()
        clock.advance(by: 60)
    }

    func testTeaserShowsNextGroupOnlyDuringLastPhaseOfGroup() {
        model.start()
        XCTAssertNil(model.upcomingGroup)
        clock.advance(by: 10)
        XCTAssertEqual(model.upcomingGroup?.teaser, "Następne: Grupa 2 · 1:00")
        clock.advance(by: 50)
        XCTAssertNil(model.upcomingGroup)
        model.move(.next)
        clock.advance(by: 15)
        XCTAssertEqual(model.currentPhaseName, "Rozluźnij 3")
        XCTAssertNil(model.upcomingGroup)
    }

    func testPreviewShowsNextGroupWithoutBreathAndStartsItByItselfAfterFiveSeconds() {
        reachPreviewOfGroup2()
        XCTAssertEqual(model.player.state, .running(step: 2, startedAt: at(60)))
        XCTAssertEqual(model.currentPreview?.name, "Grupa 2")
        XCTAssertEqual(model.currentGroupName, "Grupa 2")
        XCTAssertNil(model.currentBreath)
        XCTAssertNil(model.upcomingGroup)
        XCTAssertEqual(model.remainingInPhase, 5, accuracy: 0.001)
        clock.advance(by: 4.9)
        XCTAssertNotNil(model.currentPreview)
        clock.advance(by: 0.2)
        XCTAssertNil(model.currentPreview)
        XCTAssertEqual(model.player.state, .running(step: 3, startedAt: at(65)))
        XCTAssertEqual(model.currentPhaseName, "Napinanie 2")
        XCTAssertEqual(signals.plans.count, 1)
    }

    func testPreviewTapsHapticsOnEntryCountdownAndGroupStart() {
        reachPreviewOfGroup2()
        let before = haptics.played.count
        for _ in 0..<5 { clock.advance(by: 1) }
        XCTAssertEqual(Array(haptics.played.dropFirst(before)), [.countdown, .countdown, .countdown, .phaseStarted])
    }

    func testTapOnPreviewPausesAndResumeReplansGroupStart() {
        model.start()
        model.pausePreview()
        XCTAssertEqual(model.player.state, .running(step: 0, startedAt: at(0)))
        clock.advance(by: 62)
        model.pausePreview()
        XCTAssertEqual(model.player.state, .paused(step: 2, elapsed: 2))
        XCTAssertEqual(phaseSignals, [])
        XCTAssertEqual(notifier.pending, [])
        XCTAssertEqual(model.currentPreview?.name, "Grupa 2")
        clock.advance(by: 30)
        model.resume()
        XCTAssertEqual(phaseSignals.first, ScheduledSignal(at: at(95), signal: tense))
        XCTAssertEqual(notifier.pending.first, PhaseAlert(at: at(105), title: "Rozluźnij 2"))
    }

    func testGoToLandsOnGroupPreviewWithSignalNowAndIgnoresOutOfRange() {
        model.goTo(group: 1)
        XCTAssertEqual(model.player.state, .ready)
        model.start()
        clock.advance(by: 3)
        model.goTo(group: 2)
        XCTAssertEqual(model.player.state, .running(step: 5, startedAt: at(3)))
        XCTAssertEqual(model.currentPreview?.name, "Grupa 3")
        XCTAssertEqual(phaseSignals.first, ScheduledSignal(at: at(3), signal: .groupPreview))
        let plans = signals.plans.count
        model.goTo(group: 3)
        model.goTo(group: -1)
        XCTAssertEqual(model.player.state, .running(step: 5, startedAt: at(3)))
        XCTAssertEqual(signals.plans.count, plans)
        model.goTo(group: 0)
        XCTAssertEqual(model.player.state, .running(step: 0, startedAt: at(3)))
        XCTAssertEqual(phaseSignals.first, ScheduledSignal(at: at(3), signal: tense))
    }
}
