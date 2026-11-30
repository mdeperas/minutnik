import Foundation

struct LookColor: Equatable {
    let red: Double
    let green: Double
    let blue: Double
    let alpha: Double

    init(hex: UInt32, alpha: Double = 1) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
        self.alpha = alpha
    }

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
        alpha = 1
    }

    var luminance: Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    func contrast(with other: LookColor) -> Double {
        let (light, dark) = luminance > other.luminance ? (luminance, other.luminance) : (other.luminance, luminance)
        return (light + 0.05) / (dark + 0.05)
    }
}

struct StageLook: Equatable {
    let fill: LookColor
    let label: LookColor
    let stroke: LookColor
}

struct SkyStop: Equatable {
    let color: LookColor
    let location: Double
}

enum Palette: String, CaseIterable, Identifiable {
    case night = "noc"
    case dawn = "swit"

    static let defaultsKey = "minutnik.wyglad"

    init(stored: String?) {
        self = stored.flatMap(Palette.init(rawValue:)) ?? .night
    }

    var id: String { rawValue }

    var label: String {
        switch self {
        case .night: "Noc"
        case .dawn: "Świt"
        }
    }

    var isDark: Bool { self == .night }

    var sky: [SkyStop] {
        switch self {
        case .night: [SkyStop(color: LookColor(hex: 0x232A63), location: 0), SkyStop(color: LookColor(hex: 0x1B2150), location: 0.45),
                      SkyStop(color: LookColor(hex: 0x141A3D), location: 1)]
        case .dawn: [SkyStop(color: LookColor(hex: 0xFFD9C4), location: 0), SkyStop(color: LookColor(hex: 0xFFF1E2), location: 0.42),
                     SkyStop(color: LookColor(hex: 0xEFE9FF), location: 1)]
        }
    }

    var text: LookColor { isDark ? LookColor(hex: 0xFFFFFF) : LookColor(hex: 0x2B2350) }
    var secondaryText: LookColor { isDark ? LookColor(hex: 0xD3D9E2) : LookColor(hex: 0x544C70) }
    var track: LookColor { isDark ? LookColor(hex: 0xFFFFFF, alpha: 0.16) : LookColor(hex: 0x2B2350, alpha: 0.12) }
    var card: LookColor { isDark ? LookColor(hex: 0xFFFFFF, alpha: 0.08) : LookColor(hex: 0xFFFFFF, alpha: 0.62) }
    var cardLine: LookColor { isDark ? LookColor(hex: 0xFFFFFF, alpha: 0.16) : LookColor(hex: 0x2B2350, alpha: 0.10) }
    var surface: LookColor { isDark ? LookColor(hex: 0x1B2150) : LookColor(hex: 0xFFF1E2) }
    var button: LookColor { isDark ? LookColor(hex: 0xEEF0FF) : LookColor(hex: 0x2B2350) }
    var buttonText: LookColor { isDark ? LookColor(hex: 0x1B2150) : LookColor(hex: 0xFFFFFF) }
    var onFill: LookColor { isDark ? LookColor(hex: 0x1B2150) : LookColor(hex: 0x2B2350) }
    var fieldStrength: Double { isDark ? 0.34 : 0.55 }
    static let fieldStops: [(strength: Double, location: Double)] = [(1.15, 0), (1, 0.75), (0.6, 1)]

    func field(_ stage: BoxBreath.Stage, over sky: LookColor) -> LookColor {
        let fill = look(stage).fill
        let alpha = fieldStrength * (Self.fieldStops.map(\.strength).max() ?? 1)
        func channel(_ below: Double, _ above: Double) -> Double {
            let blended = isDark ? 1 - (1 - below) * (1 - above) : above
            return below + alpha * (blended - below)
        }
        return LookColor(red: channel(sky.red, fill.red), green: channel(sky.green, fill.green), blue: channel(sky.blue, fill.blue))
    }
    var accent: LookColor { look(.tension).stroke }

    func look(_ stage: BoxBreath.Stage) -> StageLook {
        switch (self, stage) {
        case (.night, .inhale): Self.bright(0xB9A6FF)
        case (.night, .holdFull), (.night, .holdEmpty): Self.bright(0xFFD36E)
        case (.night, .exhale): Self.bright(0x94E5B5)
        case (.dawn, .inhale): Self.soft(fill: 0xA48FF5, label: 0x5B45B8)
        case (.dawn, .holdFull), (.dawn, .holdEmpty): Self.soft(fill: 0xF5B942, label: 0x835200)
        case (.dawn, .exhale): Self.soft(fill: 0x62CF95, label: 0x1B6B42)
        }
    }

    func look(_ kind: PhaseKind) -> StageLook {
        switch (self, kind) {
        case (_, .relaxation): look(.exhale)
        case (.night, .tension): StageLook(fill: LookColor(hex: 0x5AD4ED), label: LookColor(hex: 0xB1EFFB), stroke: LookColor(hex: 0x5AD4ED))
        case (.dawn, .tension): Self.soft(fill: 0x45C3DC, label: 0x0B5F73)
        }
    }

    private static func bright(_ hex: UInt32) -> StageLook {
        StageLook(fill: LookColor(hex: hex), label: LookColor(hex: hex), stroke: LookColor(hex: hex))
    }

    private static func soft(fill: UInt32, label: UInt32) -> StageLook {
        StageLook(fill: LookColor(hex: fill), label: LookColor(hex: label), stroke: LookColor(hex: label))
    }
}
