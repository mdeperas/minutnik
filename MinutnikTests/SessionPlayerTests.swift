import XCTest
@testable import Minutnik

final class SessionPlayerTests: XCTestCase {
    private let t0 = Date(timeIntervalSinceReferenceDate: 1_000)

    private func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

    private func prm(groups: Int = 3) -> SessionPlayer {
        SessionPlayer(steps: (0..<groups).flatMap { group in
            [PlayerStep(groupIndex: group, phaseIndex: 0, duration: 10), PlayerStep(groupIndex: group, phaseIndex: 1, duration: 50)]
        })
    }

    private func started(groups: Int = 3) -> SessionPlayer {
        var player = prm(groups: groups)
        _ = player.start(now: at(0))
        return player
    }

    func testBuildsStepsFromSetInOrder() throws {
        let set = try XCTUnwrap(ExerciseCatalog.bundled().sets.first)
        let player = SessionPlayer(set: set)
        XCTAssertEqual(player.steps.count, 41)
        XCTAssertEqual(player.phaseCount, 27)
        XCTAssertEqual(player.steps[0], PlayerStep(groupIndex: 0, phaseIndex: 0, duration: 30))
        XCTAssertEqual(player.steps[1], .preview(groupIndex: 1))
        XCTAssertEqual(player.steps[3], PlayerStep(groupIndex: 1, phaseIndex: 1, duration: 50))
        XCTAssertEqual(player.steps[5], PlayerStep(groupIndex: 2, phaseIndex: 0, duration: 10))
        XCTAssertEqual(player.steps[38], PlayerStep(groupIndex: 13, phaseIndex: 0, duration: 120))
        XCTAssertEqual(player.steps[39], .preview(groupIndex: 14))
    }

    func testReadyStartsFirstPhase() {
        var player = prm()
        XCTAssertEqual(player.state, .ready)
        XCTAssertEqual(player.remainingInSession(now: at(0)), 180)
        XCTAssertEqual(player.start(now: at(0)), [.phaseStarted(step: 0, at: at(0))])
        XCTAssertEqual(player.state, .running(step: 0, startedAt: at(0)))
    }

    func testStartWhenNotReadyDoesNothing() {
        var player = started()
        XCTAssertEqual(player.start(now: at(5)), [])
        XCTAssertEqual(player.state, .running(step: 0, startedAt: at(0)))
    }

    func testEmptySessionFinishesAtStart() {
        var player = SessionPlayer(steps: [])
        XCTAssertEqual(player.start(now: at(0)), [.sessionFinished(at: at(0))])
        XCTAssertEqual(player.state, .finished)
    }

    func testTickBeforePhaseEndChangesNothing() {
        var player = started()
        XCTAssertEqual(player.tick(now: at(9.9)), [])
        XCTAssertEqual(player.remainingInPhase(now: at(9.9)), 0.1, accuracy: 0.0001)
    }

    func testPhaseEndStartsNextPhaseExactlyAtEnd() {
        var player = started()
        XCTAssertEqual(player.tick(now: at(10.4)), [.phaseStarted(step: 1, at: at(10))])
        XCTAssertEqual(player.state, .running(step: 1, startedAt: at(10)))
    }

    func testLastPhaseEndFinishesSession() {
        var player = started(groups: 1)
        XCTAssertEqual(player.tick(now: at(60)), [.phaseStarted(step: 1, at: at(10)), .sessionFinished(at: at(60))])
        XCTAssertEqual(player.state, .finished)
        XCTAssertEqual(player.remainingInSession(now: at(60)), 0)
    }

    func testWakingAfterThreeMinutesCatchesUpThroughManyPhases() {
        var player = started(groups: 4)
        let events = player.tick(now: at(185))
        XCTAssertEqual(events, [
            .phaseStarted(step: 1, at: at(10)),
            .phaseStarted(step: 2, at: at(60)),
            .phaseStarted(step: 3, at: at(70)),
            .phaseStarted(step: 4, at: at(120)),
            .phaseStarted(step: 5, at: at(130)),
            .phaseStarted(step: 6, at: at(180)),
        ])
        XCTAssertEqual(player.state, .running(step: 6, startedAt: at(180)))
        XCTAssertEqual(player.remainingInSession(now: at(185)), 55)
    }

    func testWakingAfterSessionEndFinishesAtScheduledTime() {
        var player = started(groups: 2)
        let events = player.tick(now: at(500))
        XCTAssertEqual(events.last, .sessionFinished(at: at(120)))
        XCTAssertEqual(player.state, .finished)
    }

    func testPauseFreezesRemainingTime() {
        var player = started()
        XCTAssertEqual(player.pause(now: at(4)), [])
        XCTAssertEqual(player.state, .paused(step: 0, elapsed: 4))
        XCTAssertEqual(player.tick(now: at(400)), [])
        XCTAssertEqual(player.remainingInPhase(now: at(400)), 6)
        XCTAssertEqual(player.remainingInSession(now: at(400)), 176)
        XCTAssertEqual(player.upcomingPhaseEnds(), [])
    }

    func testPauseAfterMissedPhaseEndCatchesUpFirst() {
        var player = started()
        XCTAssertEqual(player.pause(now: at(12)), [.phaseStarted(step: 1, at: at(10))])
        XCTAssertEqual(player.state, .paused(step: 1, elapsed: 2))
    }

    func testResumeContinuesWithoutDrift() {
        var player = started()
        _ = player.pause(now: at(4))
        XCTAssertEqual(player.resume(now: at(100)), [])
        XCTAssertEqual(player.state, .running(step: 0, startedAt: at(96)))
        XCTAssertEqual(player.tick(now: at(105.9)), [])
        XCTAssertEqual(player.tick(now: at(106)), [.phaseStarted(step: 1, at: at(106))])
    }

    func testRepeatedPauseResumeDoesNotDrift() {
        var player = started(groups: 1)
        var now: TimeInterval = 0
        for _ in 0..<20 {
            now += 1.3
            _ = player.pause(now: at(now))
            now += 7.7
            _ = player.resume(now: at(now))
        }
        XCTAssertEqual(player.remainingInSession(now: at(now)), 60 - 26, accuracy: 0.0001)
    }

    func testResumeWhenRunningDoesNothing() {
        var player = started()
        XCTAssertEqual(player.resume(now: at(3)), [])
        XCTAssertEqual(player.state, .running(step: 0, startedAt: at(0)))
    }

    func testSkipStartsNextPhaseNow() {
        var player = started()
        XCTAssertEqual(player.skip(now: at(3)), [.phaseStarted(step: 1, at: at(3))])
        XCTAssertEqual(player.state, .running(step: 1, startedAt: at(3)))
    }

    func testSkipWhilePausedRunsNextPhase() {
        var player = started()
        _ = player.pause(now: at(3))
        XCTAssertEqual(player.skip(now: at(30)), [.phaseStarted(step: 1, at: at(30))])
        XCTAssertEqual(player.state, .running(step: 1, startedAt: at(30)))
    }

    func testSkipLastPhaseFinishesSession() {
        var player = started(groups: 1)
        _ = player.skip(now: at(1))
        XCTAssertEqual(player.skip(now: at(2)), [.sessionFinished(at: at(2))])
        XCTAssertEqual(player.state, .finished)
    }

    func testStopEndsSessionWithoutFinish() {
        var player = started()
        XCTAssertEqual(player.stop(now: at(5)), [.sessionStopped(at: at(5))])
        XCTAssertEqual(player.state, .stopped)
        XCTAssertEqual(player.skip(now: at(6)), [])
        XCTAssertEqual(player.resume(now: at(6)), [])
        XCTAssertEqual(player.remainingInSession(now: at(6)), 0)
    }

    func testStopWhilePaused() {
        var player = started()
        _ = player.pause(now: at(5))
        XCTAssertEqual(player.stop(now: at(9)), [.sessionStopped(at: at(9))])
    }

    func testStopInReadyDoesNothing() {
        var player = prm()
        XCTAssertEqual(player.stop(now: at(0)), [])
        XCTAssertEqual(player.state, .ready)
    }

    func testUpcomingPhaseEndsListWholeRestOfSession() {
        var player = started(groups: 2)
        _ = player.tick(now: at(15))
        XCTAssertEqual(player.upcomingPhaseEnds(), [
            PhaseEnd(step: 1, at: at(60)),
            PhaseEnd(step: 2, at: at(70)),
            PhaseEnd(step: 3, at: at(120)),
        ])
    }

    func testUpcomingPhaseEndsShiftAfterPause() {
        var player = started(groups: 1)
        _ = player.pause(now: at(5))
        _ = player.resume(now: at(25))
        XCTAssertEqual(player.upcomingPhaseEnds().map(\.at), [at(30), at(80)])
    }

    func testSkipLastPhaseWhilePausedFinishesSession() {
        var player = started(groups: 1)
        _ = player.skip(now: at(1))
        _ = player.pause(now: at(2))
        XCTAssertEqual(player.skip(now: at(9)), [.sessionFinished(at: at(9))])
        XCTAssertEqual(player.state, .finished)
    }

    func testSkipAfterLongBackgroundSkipsPhaseWhereNowFalls() {
        var player = started()
        XCTAssertEqual(player.skip(now: at(65)), [
            .phaseStarted(step: 1, at: at(10)),
            .phaseStarted(step: 2, at: at(60)),
            .phaseStarted(step: 3, at: at(65)),
        ])
    }

    func testFinishedIgnoresEveryAction() {
        var player = started(groups: 1)
        _ = player.tick(now: at(60))
        let before = player
        XCTAssertEqual(player.pause(now: at(61)) + player.resume(now: at(61)) + player.skip(now: at(61)) + player.stop(now: at(61)) + player.tick(now: at(61)), [])
        XCTAssertEqual(player, before)
    }

    func testPauseWithClockBeforePhaseStartKeepsFullPhase() {
        var player = started()
        _ = player.pause(now: at(-3))
        XCTAssertEqual(player.state, .paused(step: 0, elapsed: 0))
        XCTAssertEqual(player.remainingInPhase(now: at(-3)), 10)
    }

    private func withPreviews() -> SessionPlayer {
        SessionPlayer(set: ExerciseSet(name: "Test", groups: [
            ExerciseGroup(name: "A", phases: [ExercisePhase(name: "Napinanie", durationSeconds: 10, instructions: nil),
                                              ExercisePhase(name: "Rozluźnienie", durationSeconds: 50, instructions: nil)]),
            ExerciseGroup(name: "Pusta", phases: []),
            ExerciseGroup(name: "B", phases: [ExercisePhase(name: "Relaks", durationSeconds: 30, instructions: nil)]),
        ]))
    }

    func testPreviewGoesBeforeEveryNonFirstGroupWithPhases() {
        let player = withPreviews()
        XCTAssertEqual(player.steps, [
            PlayerStep(groupIndex: 0, phaseIndex: 0, duration: 10),
            PlayerStep(groupIndex: 0, phaseIndex: 1, duration: 50),
            PlayerStep(groupIndex: 2, phaseIndex: nil, duration: PlayerStep.previewSeconds),
            PlayerStep(groupIndex: 2, phaseIndex: 0, duration: 30),
        ])
        XCTAssertEqual(player.remainingInSession(now: at(0)), 95)
    }

    func testPhaseCountSkipsPreviews() {
        let player = withPreviews()
        XCTAssertEqual(player.phaseCount, 3)
        XCTAssertEqual((0...4).map(player.phasesBefore), [0, 1, 2, 2, 3])
    }

    func testUpcomingGroupOnlyOnLastPhaseBeforePreview() {
        let player = withPreviews()
        XCTAssertEqual((0...3).map(player.upcomingGroup), [nil, 2, nil, nil])
    }

    func testNoCountdownOnlyBeforeEnteringPreview() {
        let player = withPreviews()
        XCTAssertEqual((0...3).map(player.countsDown), [true, false, true, true])
    }

    func testPreviewEndsAndGroupStartsByItselfAtPlannedTime() {
        var player = withPreviews()
        _ = player.start(now: at(0))
        _ = player.tick(now: at(10))
        XCTAssertEqual(player.tick(now: at(60.1)), [.phaseStarted(step: 2, at: at(60))])
        XCTAssertEqual(player.tick(now: at(64.9)), [])
        XCTAssertEqual(player.tick(now: at(65.2)), [.phaseStarted(step: 3, at: at(65))])
        XCTAssertEqual(player.state, .running(step: 3, startedAt: at(65)))
    }

    func testGoToLandsOnGroupPreviewFromNowAndUnpauses() {
        var player = withPreviews()
        _ = player.start(now: at(0))
        _ = player.pause(now: at(4))
        XCTAssertEqual(player.goTo(group: 2, now: at(20)), [.phaseStarted(step: 2, at: at(20))])
        XCTAssertEqual(player.state, .running(step: 2, startedAt: at(20)))
        XCTAssertEqual(player.goTo(group: 0, now: at(21)), [.phaseStarted(step: 0, at: at(21))])
        XCTAssertEqual(player.state, .running(step: 0, startedAt: at(21)))
    }

    func testGoToOutsideGroupsOrEmptyGroupOrNotInSessionDoesNothing() {
        var ready = withPreviews()
        XCTAssertEqual(ready.goTo(group: 2, now: at(0)), [])
        XCTAssertEqual(ready.state, .ready)
        var player = withPreviews()
        _ = player.start(now: at(0))
        let before = player
        for group in [-1, 1, 3] { XCTAssertEqual(player.goTo(group: group, now: at(5)), []) }
        XCTAssertEqual(player, before)
    }

    func testGoToCatchesUpMissedPhasesFirst() {
        var player = withPreviews()
        _ = player.start(now: at(0))
        XCTAssertEqual(player.goTo(group: 0, now: at(12)), [.phaseStarted(step: 1, at: at(10)), .phaseStarted(step: 0, at: at(12))])
    }
}
