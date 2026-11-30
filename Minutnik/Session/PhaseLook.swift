import Foundation

enum PhaseKind: Equatable {
    case tension
    case relaxation

    init(phaseName: String) {
        self = phaseName.lowercased().hasPrefix("napin") ? .tension : .relaxation
    }

    func highlights(_ instructionLabel: String) -> Bool {
        switch self {
        case .tension: instructionLabel == "Napnij"
        case .relaxation: ["Puść", "Poczuj"].contains(instructionLabel)
        }
    }
}

struct PhaseLook: Equatable {
    static let ringLineFraction = 10.0 / 200
    static let smallestScale = 0.8

    let kind: PhaseKind
    let remainingFraction: Double
    let scale: Double
    let digits: String

    init(phaseName: String, remaining: TimeInterval, duration: TimeInterval, reduceMotion: Bool) {
        kind = PhaseKind(phaseName: phaseName)
        let elapsed = duration > 0 ? min(1, max(0, 1 - remaining / duration)) : 1
        remainingFraction = 1 - elapsed
        let shrink = (1 - Self.smallestScale) * elapsed
        scale = reduceMotion ? 1 : kind == .tension ? 1 - shrink : Self.smallestScale + shrink
        let seconds = Int(max(0, remaining).rounded(.up))
        digits = seconds < 60 ? "\(seconds)" : ClockText.minutesSeconds(remaining)
    }
}
