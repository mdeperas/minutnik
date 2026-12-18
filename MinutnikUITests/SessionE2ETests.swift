import XCTest

final class SessionE2ETests: XCTestCase {
    private var app: XCUIApplication!

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-e2e"]
        app.launch()
    }

    @MainActor private var card: XCUIElement { app.descendants(matching: .any)["session.card"] }
    @MainActor private var group: XCUIElement { app.staticTexts["session.group"] }
    @MainActor private var phase: XCUIElement { app.staticTexts["session.phase"] }

    @MainActor
    private func relaunch(timeScale: Int) {
        app.terminate()
        app.launchEnvironment["MINUTNIK_E2E_TIME_SCALE"] = "\(timeScale)"
        app.launch()
    }

    @MainActor
    private func startFirstSet() {
        app.buttons["start.set.0"].tap()
        app.buttons["session.start"].tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5))
    }

    @MainActor
    private func swipe(toGroup name: String) {
        for _ in 0..<20 where group.label != name { card.swipeLeft() }
        XCTAssertEqual(group.label, name)
    }

    @MainActor
    private func waitFor(_ element: XCUIElement, labelStartingWith prefix: String, timeout: TimeInterval = 20) {
        let match = expectation(for: NSPredicate(format: "label BEGINSWITH %@", prefix), evaluatedWith: element)
        wait(for: [match], timeout: timeout)
    }

    @MainActor
    func testListShowsSetsWithSummary() {
        let first = app.buttons["start.set.0"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(first.label.contains("12 grup · 17 min"), first.label)
        XCTAssertFalse(app.buttons["start.set.1"].exists)
    }

    @MainActor
    func testRunPauseSwipeBothWaysAndStopFirstSet() {
        startFirstSet()
        let remaining = app.staticTexts["session.remainingPhase"]
        XCTAssertTrue(remaining.waitForExistence(timeout: 5))
        XCTAssertTrue(remaining.label.hasPrefix("Zostało "))
        XCTAssertEqual(group.label, "Wstęp")
        XCTAssertFalse(app.staticTexts["session.groupPosition"].exists)
        XCTAssertFalse(app.buttons["session.skip"].exists)
        let carousel = app.descendants(matching: .any)["session.carousel"]
        XCTAssertEqual(carousel.value as? String, "1 z 15")
        card.swipeRight()
        XCTAssertEqual(group.label, "Wstęp")
        card.swipeLeft()
        waitFor(group, labelStartingWith: "Przedramiona", timeout: 5)
        XCTAssertEqual(app.staticTexts["session.groupPosition"].label, "Grupa 1 z 12")
        XCTAssertEqual(phase.label, "Następne")
        XCTAssertEqual(carousel.value as? String, "2 z 15")
        app.buttons["session.pause"].tap()
        XCTAssertTrue(app.buttons["session.resume"].waitForExistence(timeout: 5))
        card.swipeLeft()
        waitFor(app.staticTexts["session.groupPosition"], labelStartingWith: "Grupa 2 z 12", timeout: 5)
        XCTAssertTrue(app.buttons["session.pause"].waitForExistence(timeout: 5))
        card.swipeRight()
        waitFor(app.staticTexts["session.groupPosition"], labelStartingWith: "Grupa 1 z 12", timeout: 5)
        app.buttons["session.pause"].tap()
        app.buttons["session.stop"].tap()
        XCTAssertEqual(phase.label, "Przerwano")
        app.buttons["session.done"].tap()
        XCTAssertTrue(app.buttons["start.set.0"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testNoBackOrStopWhileRunningResumeTakesPauseSpotStopFromPause() {
        startFirstSet()
        XCTAssertEqual(app.navigationBars.buttons.count, 0)
        XCTAssertFalse(app.buttons["session.stop"].exists)
        let pauseFrame = app.buttons["session.pause"].frame
        app.buttons["session.pause"].tap()
        XCTAssertTrue(app.buttons["session.resume"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["session.resume"].frame, pauseFrame)
        XCTAssertTrue(app.buttons["session.stop"].isHittable)
        XCTAssertEqual(app.navigationBars.buttons.count, 0)
        app.buttons["session.stop"].tap()
        app.buttons["session.done"].tap()
        XCTAssertTrue(app.buttons["start.set.0"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSwipingToLastGroupEndsSessionAfterRelaxAndReturn() {
        relaunch(timeScale: 10)
        startFirstSet()
        swipe(toGroup: "Pełny relaks")
        waitFor(phase, labelStartingWith: "Relaks", timeout: 5)
        XCTAssertTrue(app.descendants(matching: .any)["session.breath"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["session.groupPosition"].exists)
        XCTAssertTrue(app.staticTexts["session.upcoming"].label.hasPrefix("Następne: Powrót"), app.staticTexts["session.upcoming"].label)
        card.swipeLeft()
        waitFor(group, labelStartingWith: "Powrót", timeout: 5)
        card.swipeLeft()
        XCTAssertEqual(group.label, "Powrót")
        XCTAssertTrue(app.buttons["session.done"].waitForExistence(timeout: 15))
        XCTAssertEqual(phase.label, "Koniec sesji")
        app.buttons["session.done"].tap()
        XCTAssertTrue(app.buttons["start.set.0"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testFigureFollowsPhase() throws {
        startFirstSet()
        swipe(toGroup: "Przedramiona")
        app.buttons["session.pause"].tap()
        XCTAssertTrue(app.buttons["session.resume"].waitForExistence(timeout: 5))
        let figure = app.images["session.figure"]
        XCTAssertTrue(figure.waitForExistence(timeout: 5))
        let tensed = figure.value as? String ?? ""
        XCTAssertTrue(tensed.hasSuffix("-napiecie"), tensed)
        let folder = URL(fileURLWithPath: "/tmp/minutnik-wyglad")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appendingPathComponent("ios-rycina.png"))
        app.buttons["session.resume"].tap()
        waitFor(phase, labelStartingWith: "Rozluźni")
        XCTAssertEqual(figure.value as? String, tensed.replacingOccurrences(of: "-napiecie", with: "-rozluznienie"))
    }

    @MainActor
    func testRelaxationShowsBoxBreathAndFigureZooms() {
        startFirstSet()
        swipe(toGroup: "Przedramiona")
        waitFor(phase, labelStartingWith: "Napinanie", timeout: 10)
        XCTAssertFalse(app.descendants(matching: .any)["session.breath"].exists)
        waitFor(phase, labelStartingWith: "Rozluźni")
        let breath = app.descendants(matching: .any)["session.breath"]
        XCTAssertTrue(breath.waitForExistence(timeout: 5))
        XCTAssertTrue(breath.label.hasPrefix("Oddech: "), breath.label)
        XCTAssertTrue(app.staticTexts["session.remainingPhase"].exists)
        app.images["session.figure"].tap()
        XCTAssertTrue(app.images["session.figureZoomed"].waitForExistence(timeout: 5))
        app.images["session.figureZoomed"].tap()
        XCTAssertTrue(app.images["session.figureZoomed"].waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testSessionFitsWithPwaSizedRing() throws {
        startFirstSet()
        swipe(toGroup: "Przedramiona")
        let ring = app.descendants(matching: .any)["session.ring"]
        let instructions = app.descendants(matching: .any)["session.instructions"]
        for (name, phaseName) in [("napinanie", "Napinanie"), ("rozluznienie", "Rozluźni")] {
            waitFor(phase, labelStartingWith: phaseName)
            XCTAssertTrue(ring.waitForExistence(timeout: 5))
            let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["MINUTNIK_ZRZUTY"] ?? NSTemporaryDirectory())
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appendingPathComponent("minutnik-porownanie-\(name)-ios.png"))
            XCTAssertGreaterThanOrEqual(ring.frame.height, 100, name)
            XCTAssertLessThanOrEqual(instructions.frame.maxY, app.descendants(matching: .any)["session.carousel"].frame.minY, name)
            let more = app.buttons["session.instructionsMore"]
            if more.exists {
                more.tap()
                let expanded = app.descendants(matching: .any)["session.instructionsExpanded"].firstMatch
                XCTAssertTrue(expanded.waitForExistence(timeout: 5), name)
                expanded.tap()
                XCTAssertTrue(expanded.waitForNonExistence(timeout: 5), name)
            }
        }
    }

    @MainActor
    func testPreviewBetweenGroupsPausesOnTapAndStartsGroupByItself() {
        startFirstSet()
        swipe(toGroup: "Przedramiona")
        waitFor(phase, labelStartingWith: "Rozluźni")
        XCTAssertTrue(app.staticTexts["session.upcoming"].label.hasPrefix("Następne: "), app.staticTexts["session.upcoming"].label)
        card.swipeLeft()
        waitFor(phase, labelStartingWith: "Następne", timeout: 5)
        XCTAssertEqual(app.staticTexts["session.groupPosition"].label, "Grupa 2 z 12")
        XCTAssertTrue(app.staticTexts["session.upcoming"].label.hasPrefix("Ćwiczenie "), app.staticTexts["session.upcoming"].label)
        app.descendants(matching: .any)["session.ring"].tap()
        XCTAssertTrue(app.buttons["session.resume"].waitForExistence(timeout: 5))
        XCTAssertEqual(phase.label, "Następne")
        app.buttons["session.resume"].tap()
        let started = expectation(for: NSPredicate(format: "label == %@", "Napinanie"), evaluatedWith: phase)
        wait(for: [started], timeout: 10)
        XCTAssertEqual(app.staticTexts["session.groupPosition"].label, "Grupa 2 z 12")
    }
}
