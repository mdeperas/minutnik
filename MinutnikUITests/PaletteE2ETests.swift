import XCTest

final class PaletteE2ETests: XCTestCase {
    @MainActor
    func testNightIsDefaultAndChosenDawnSurvivesRelaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["-e2e"]
        app.launch()
        let night = app.buttons["start.palette.noc"]
        let dawn = app.buttons["start.palette.swit"]
        XCTAssertTrue(dawn.waitForExistence(timeout: 5))
        XCTAssertTrue(night.isSelected)
        dawn.tap()
        XCTAssertTrue(dawn.isSelected)
        app.terminate()

        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["start.palette.swit"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["start.palette.swit"].isSelected)
        app.buttons["start.set.0"].tap()
        XCTAssertTrue(app.buttons["session.start"].waitForExistence(timeout: 5))
    }
}
