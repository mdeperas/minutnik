import XCTest
@testable import Minutnik

final class GroupCarouselTests: XCTestCase {
    private let steps = SessionPlayer(set: ExerciseSet(name: "Test", groups: [
        ExerciseGroup(name: "Wstęp", phases: [ExercisePhase(name: "Wstęp", durationSeconds: 30, instructions: nil)]),
        ExerciseGroup(name: "Pusta", phases: []),
        ExerciseGroup(name: "Dłonie", phases: [
            ExercisePhase(name: "Napinanie", durationSeconds: 10, instructions: nil),
            ExercisePhase(name: "Rozluźnienie", durationSeconds: 50, instructions: nil),
        ]),
        ExerciseGroup(name: "Powrót", phases: [ExercisePhase(name: "Powrót", durationSeconds: 30, instructions: nil)]),
    ])).steps

    func testPositionCountsOnlyGroupsWithStepsAndPreviewBelongsToItsGroup() {
        let first = GroupCarousel(steps: steps, at: 0)
        XCTAssertEqual(first.label, "1 z 3")
        XCTAssertNil(first.previousGroup)
        XCTAssertEqual(first.nextGroup, 2)
        for step in 1...3 {
            let middle = GroupCarousel(steps: steps, at: step)
            XCTAssertEqual(middle.label, "2 z 3")
            XCTAssertEqual(middle.target(of: .previous), 0)
            XCTAssertEqual(middle.target(of: .next), 3)
        }
        let last = GroupCarousel(steps: steps, at: 5)
        XCTAssertEqual(last.label, "3 z 3")
        XCTAssertNil(last.target(of: .next))
    }

    func testSwipeTurnsAfterQuarterWidthOrFlickAndOnlyWhereThereIsAGroup() {
        let middle = GroupCarousel(steps: steps, at: 2)
        func move(_ dx: Double, dy: Double = 0, predicted: Double? = nil, on carousel: GroupCarousel? = nil) -> CarouselMove? {
            GroupSwipe.move(dx: dx, dy: dy, predictedDx: predicted ?? dx, width: 400, carousel: carousel ?? middle)
        }
        XCTAssertEqual(move(-100), .next)
        XCTAssertEqual(move(100), .previous)
        XCTAssertNil(move(-99))
        XCTAssertEqual(move(-40, predicted: -200), .next)
        XCTAssertNil(move(-40, predicted: -199))
        XCTAssertNil(move(-40, predicted: 300))
        XCTAssertNil(move(-120, dy: 130))
        XCTAssertNil(move(0, predicted: -300))
        XCTAssertNil(move(150, on: GroupCarousel(steps: steps, at: 0)))
        XCTAssertNil(move(-150, on: GroupCarousel(steps: steps, at: 5)))
    }

    func testCardFollowsFingerAndResistsWhereThereIsNoGroup() {
        let first = GroupCarousel(steps: steps, at: 0)
        XCTAssertEqual(GroupSwipe.offset(dx: -80, dy: 10, carousel: first), -80)
        XCTAssertEqual(GroupSwipe.offset(dx: 80, dy: 10, carousel: first), 20)
        XCTAssertEqual(GroupSwipe.offset(dx: -80, dy: 90, carousel: first), 0)
        XCTAssertEqual(GroupSwipe.offset(dx: 80, dy: 0, carousel: nil), 0)
    }
}
