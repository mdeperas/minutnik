import Foundation

struct GroupPreview: Equatable {
    static let label = "Następne"

    let name: String
    let duration: String

    init(groupIndex: Int, in set: ExerciseSet) {
        let group = set.groups[groupIndex]
        name = group.name
        duration = ClockText.minutesSeconds(TimeInterval(group.phases.reduce(0) { $0 + $1.durationSeconds }))
    }

    var teaser: String { "\(Self.label): \(name) · \(duration)" }

    var alertTitle: String { "\(Self.label): \(name)" }

    var summary: String { "Ćwiczenie \(duration) · stuknij, by wstrzymać" }

    static func startsIn(_ remaining: TimeInterval) -> String { "Start za \(Int(max(0, remaining).rounded(.up))) s" }
}
