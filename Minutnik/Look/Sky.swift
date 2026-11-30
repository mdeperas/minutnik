import Foundation

struct Twinkle: Equatable {
    let x: Double
    let y: Double
    let delay: TimeInterval
    let golden: Bool
}

struct StarTile: Equatable {
    let x: Double
    let y: Double
    let diameter: Double
    let repeatX: Double
    let repeatY: Double
    let color: LookColor
}

struct Cloud: Equatable {
    let y: Double
    let width: Double
    let period: TimeInterval
    let start: TimeInterval
    let stillX: Double
}

enum Sky {
    static let twinklePeriod: TimeInterval = 9
    static let stillTwinkle = 0.6
    static let framesPerSecond = 15.0
    static let referenceWidth = 390.0
    static let referenceHeight = 844.0
    static let warmStreak = LookColor(hex: 0xFFECD6, alpha: 0.14)
    static let coolStreak = LookColor(hex: 0xC8BEFF, alpha: 0.14)
    static let sunCore = LookColor(hex: 0xFFFAE1, alpha: 0.95)
    static let sunHalo = LookColor(hex: 0xFFE2B4, alpha: 0.45)
    static let goldenTwinkle = LookColor(hex: 0xFDE68A, alpha: 0.8)
    static let whiteTwinkle = LookColor(hex: 0xFFFFFF, alpha: 0.75)

    static let twinkles: [Twinkle] = [
        (40, 120, 0), (330, 96, 1.1), (210, 300, 2.3), (70, 470, 3.8), (350, 420, 4.6), (160, 690, 1.8), (300, 590, 3.2),
        (20, 300, 5.6), (260, 40, 6.4), (110, 220, 7.1), (360, 250, 2.9), (60, 760, 5.0), (240, 780, 0.6), (190, 160, 8.0),
    ].enumerated().map { index, star in
        Twinkle(x: star.0 / referenceWidth, y: star.1 / referenceHeight, delay: star.2, golden: index.isMultiple(of: 3))
    }

    static let fixedStars: [StarTile] = [
        StarTile(x: 23, y: 41, diameter: 2.4, repeatX: 137, repeatY: 151, color: LookColor(hex: 0xFFFFFF, alpha: 0.55)),
        StarTile(x: 97, y: 13, diameter: 2, repeatX: 173, repeatY: 127, color: LookColor(hex: 0xFFFFFF, alpha: 0.40)),
        StarTile(x: 61, y: 88, diameter: 2.4, repeatX: 211, repeatY: 193, color: LookColor(hex: 0xFDE68A, alpha: 0.50)),
        StarTile(x: 151, y: 57, diameter: 2, repeatX: 239, repeatY: 109, color: LookColor(hex: 0xFFFFFF, alpha: 0.40)),
        StarTile(x: 31, y: 170, diameter: 2.8, repeatX: 311, repeatY: 263, color: LookColor(hex: 0xDCD2FF, alpha: 0.50)),
    ]

    static let clouds: [Cloud] = [
        Cloud(y: 120 / referenceHeight, width: 120, period: 90, start: -30, stillX: 210 / referenceWidth),
        Cloud(y: 600 / referenceHeight, width: 160, period: 120, start: -80, stillX: 20 / referenceWidth),
    ]

    static let cloudFrom = -180 / referenceWidth
    static let cloudTo = 430 / referenceWidth

    static func twinkleOpacity(at time: TimeInterval?, delay: TimeInterval) -> Double {
        guard let time else { return stillTwinkle }
        let progress = cycle(time + delay, period: twinklePeriod)
        switch progress {
        case ..<0.35: return smooth(progress / 0.35)
        case ..<0.55: return 1
        case ..<0.9: return 1 - smooth((progress - 0.55) / 0.35)
        default: return 0
        }
    }

    static func twinkleScale(opacity: Double) -> Double { 0.6 + 0.4 * opacity }

    static func cloudX(_ cloud: Cloud, at time: TimeInterval?) -> Double {
        guard let time else { return cloud.stillX }
        return cloudFrom + (cloudTo - cloudFrom) * cycle(time - cloud.start, period: cloud.period)
    }

    private static func cycle(_ time: TimeInterval, period: TimeInterval) -> Double {
        let rest = time.truncatingRemainder(dividingBy: period)
        return (rest < 0 ? rest + period : rest) / period
    }

    private static func smooth(_ value: Double) -> Double {
        let clamped = min(1, max(0, value))
        return clamped * clamped * (3 - 2 * clamped)
    }
}

enum Constellation {
    static let starCount = 8
    static let cycle: TimeInterval = 3.2
    static let stagger: TimeInterval = 0.2
    static let breathCycle: TimeInterval = 6.4

    static func starOpacity(index: Int, at time: TimeInterval?) -> Double {
        guard let progress = progress(index: index, at: time) else { return 1 }
        switch progress {
        case ..<0.18: return 0.2 + 0.8 * progress / 0.18
        case ..<0.7: return 1
        default: return 1 - 0.8 * (progress - 0.7) / 0.3
        }
    }

    static func lineDrawn(index: Int, at time: TimeInterval?) -> Double {
        guard let progress = progress(index: index, at: time) else { return 1 }
        return min(1, progress / 0.3)
    }

    static func centerScale(at time: TimeInterval?) -> Double {
        guard let time else { return 0.8 }
        return 0.55 + 0.45 * (1 - cos(2 * .pi * time / breathCycle)) / 2
    }

    private static func progress(index: Int, at time: TimeInterval?) -> Double? {
        guard let time else { return nil }
        let local = time - Double(index) * stagger
        guard local >= 0 else { return 0 }
        return local.truncatingRemainder(dividingBy: cycle) / cycle
    }
}
