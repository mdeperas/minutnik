import XCTest
@testable import Minutnik

final class GroupPreviewTests: XCTestCase {
    private let set = ExerciseSet(name: "Test", groups: [
        ExerciseGroup(name: "Wstęp", phases: [ExercisePhase(name: "Wstęp", durationSeconds: 30, instructions: nil)]),
        ExerciseGroup(name: "Dłonie", phases: [
            ExercisePhase(name: "Napinanie", durationSeconds: 10, instructions: nil),
            ExercisePhase(name: "Rozluźnienie", durationSeconds: 50, instructions: nil),
        ]),
    ])

    func testTextsNameGroupAndItsWholeDuration() {
        let preview = GroupPreview(groupIndex: 1, in: set)
        XCTAssertEqual(preview.teaser, "Następne: Dłonie · 1:00")
        XCTAssertEqual(preview.alertTitle, "Następne: Dłonie")
        XCTAssertEqual(preview.summary, "Ćwiczenie 1:00 · stuknij, by wstrzymać")
        XCTAssertEqual(GroupPreview(groupIndex: 0, in: set).teaser, "Następne: Wstęp · 0:30")
    }

    func testStartCountdownRoundsUp() {
        XCTAssertEqual(GroupPreview.startsIn(4.2), "Start za 5 s")
        XCTAssertEqual(GroupPreview.startsIn(-1), "Start za 0 s")
    }
}
