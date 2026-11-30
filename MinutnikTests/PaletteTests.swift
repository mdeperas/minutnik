import XCTest
@testable import Minutnik

@MainActor
final class PaletteTests: XCTestCase {
    func testNightIsDefaultAndChoiceIsRemembered() {
        XCTAssertEqual(Palette(stored: nil), .night)
        XCTAssertEqual(Palette(stored: "coś"), .night)
        XCTAssertEqual(Palette(stored: "swit"), .dawn)
        XCTAssertEqual(Palette.allCases.map(\.label), ["Noc", "Świt"])
        let defaults = UserDefaults(suiteName: "minutnik-palette-tests")!
        defaults.removePersistentDomain(forName: "minutnik-palette-tests")
        let environment = AppEnvironment(version: AppVersion(info: [:]), clock: ManualClock(now: Date()), signals: RecordingSignalPlayer(),
            notifier: RecordingPhaseNotifier(), audioEvents: RecordingAudioEvents(), catalog: .failure(ExerciseCatalogError.missingFile),
            history: SessionHistory(storage: InMemoryHistoryStorage()), haptics: RecordingHapticPlayer(), figures: nil,
            music: RecordingMusicPlayer(), settings: defaults)
        XCTAssertEqual(environment.palette, .night)
        environment.palette = .dawn
        XCTAssertEqual(environment.palette, .dawn)
    }

    func testNightStageColorsFollowSpec() {
        let night = Palette.night
        XCTAssertEqual(night.look(.inhale).fill.hex, 0xB9A6FF)
        XCTAssertEqual(night.look(.holdFull).fill.hex, 0xFFD36E)
        XCTAssertEqual(night.look(.exhale).fill.hex, 0x94E5B5)
        XCTAssertEqual(night.look(.tension).stroke.hex, 0x5AD4ED)
        XCTAssertEqual(night.look(.tension).label.hex, 0xB1EFFB)
        XCTAssertEqual(night.sky.map(\.color.hex), [0x232A63, 0x1B2150, 0x141A3D])
    }

    func testDawnStageColorsFollowSpec() {
        let dawn = Palette.dawn
        XCTAssertEqual(dawn.look(.inhale).label.hex, 0x5B45B8)
        XCTAssertEqual(dawn.look(.inhale).fill.hex, 0xA48FF5)
        XCTAssertEqual(dawn.look(.tension).fill.hex, 0x45C3DC)
        XCTAssertEqual(dawn.look(.tension).label.hex, 0x0B5F73)
        XCTAssertEqual(dawn.look(.holdEmpty).fill.hex, 0xF5B942)
        XCTAssertEqual(dawn.look(.holdEmpty).label.hex, 0x835200)
        XCTAssertEqual(dawn.look(.exhale).label.hex, 0x1B6B42)
        XCTAssertEqual(dawn.sky.map(\.color.hex), [0xFFD9C4, 0xFFF1E2, 0xEFE9FF])
    }

    func testBothHoldsShareOneColorAndEveryOtherStageDiffers() {
        for palette in Palette.allCases {
            XCTAssertEqual(palette.look(.holdFull), palette.look(.holdEmpty))
            let distinct = [palette.look(.inhale), palette.look(.holdFull), palette.look(.exhale), palette.look(.tension)].map(\.fill)
            XCTAssertEqual(Set(distinct.map(\.hex)).count, 4)
            XCTAssertEqual(palette.look(.relaxation), palette.look(.exhale))
        }
        XCTAssertEqual(BoxBreath.Stage.allCases.filter(\.isHold), [.holdFull, .holdEmpty])
    }

    func testTextAndLabelsReachAAOnEverySkyColor() {
        for palette in Palette.allCases {
            let labels = BoxBreath.Stage.allCases.map { palette.look($0).label } + [palette.look(.tension).label]
            let strokes = BoxBreath.Stage.allCases.map { palette.look($0).stroke } + [palette.look(.tension).stroke]
            for stop in palette.sky {
                for color in labels + [palette.text, palette.secondaryText] {
                    XCTAssertGreaterThanOrEqual(color.contrast(with: stop.color), 4.5, "\(palette) \(color.hex) na \(stop.color.hex)")
                }
                for color in strokes {
                    XCTAssertGreaterThanOrEqual(color.contrast(with: stop.color), 3, "\(palette) obrys \(color.hex)")
                }
                for stage in BoxBreath.Stage.allCases {
                    let field = palette.field(stage, over: stop.color)
                    XCTAssertGreaterThanOrEqual(palette.text.contrast(with: field), 4.5, "\(palette) cyfry na polu \(stage)")
                }
            }
            for color in [palette.text, palette.secondaryText, palette.look(.tension).label, palette.look(.relaxation).label] {
                XCTAssertGreaterThanOrEqual(color.contrast(with: palette.surface), 4.5, "\(palette) \(color.hex) na karcie")
            }
            XCTAssertGreaterThanOrEqual(palette.buttonText.contrast(with: palette.button), 4.5)
            XCTAssertGreaterThanOrEqual(palette.onFill.contrast(with: palette.look(.tension).fill), 4.5)
            XCTAssertGreaterThanOrEqual(palette.onFill.contrast(with: palette.look(.relaxation).fill), 4.5)
        }
    }

    func testContrastMatchesWcagFormula() {
        XCTAssertEqual(LookColor(hex: 0xFFFFFF).contrast(with: LookColor(hex: 0x000000)), 21, accuracy: 1e-9)
        XCTAssertEqual(LookColor(hex: 0x777777).contrast(with: LookColor(hex: 0xFFFFFF)), 4.48, accuracy: 0.01)
    }
}

extension LookColor {
    var hex: UInt32 {
        [red, green, blue].reduce(0) { $0 << 8 | UInt32(($1 * 255).rounded()) }
    }
}
