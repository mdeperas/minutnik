import Foundation

enum CarouselMove: Equatable {
    case next
    case previous

    init(dx: Double) { self = dx < 0 ? .next : .previous }

    var direction: Double { self == .next ? -1 : 1 }
}

struct GroupCarousel: Equatable {
    let position: Int
    let count: Int
    let previousGroup: Int?
    let nextGroup: Int?

    init(steps: [PlayerStep], at step: Int) {
        var groups: [Int] = []
        for candidate in steps where groups.last != candidate.groupIndex { groups.append(candidate.groupIndex) }
        let index = groups.firstIndex(of: steps[step].groupIndex) ?? 0
        position = index + 1
        count = groups.count
        previousGroup = index > 0 ? groups[index - 1] : nil
        nextGroup = index + 1 < groups.count ? groups[index + 1] : nil
    }

    var label: String { "\(position) z \(count)" }

    func target(of move: CarouselMove) -> Int? {
        switch move {
        case .next: nextGroup
        case .previous: previousGroup
        }
    }
}

enum GroupSwipe {
    static let distanceFraction = 0.25
    static let flickFraction = 0.5
    static let edgeResistance = 0.25

    static func move(dx: Double, dy: Double, predictedDx: Double, width: Double, carousel: GroupCarousel) -> CarouselMove? {
        guard dx != 0, abs(dx) > abs(dy), width > 0 else { return nil }
        let move = CarouselMove(dx: dx)
        guard carousel.target(of: move) != nil else { return nil }
        let far = abs(dx) >= width * distanceFraction
        let flicked = predictedDx * dx > 0 && abs(predictedDx) >= width * flickFraction
        return far || flicked ? move : nil
    }

    static func offset(dx: Double, dy: Double, carousel: GroupCarousel?) -> Double {
        guard let carousel, dx != 0, abs(dx) > abs(dy) else { return 0 }
        return carousel.target(of: CarouselMove(dx: dx)) == nil ? dx * edgeResistance : dx
    }
}
