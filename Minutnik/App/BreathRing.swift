import SwiftUI

struct BreathRing: View {
    static let colorFade = Animation.easeInOut(duration: 1.2)

    let breath: BoxBreath
    let reduceMotion: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let line = side * PhaseLook.ringLineFraction * 0.5
            ZStack {
                glow(side: side)
                field(side: side, line: line)
                quarters(line: line)
                VStack(spacing: side * 0.03) {
                    Text("\(breath.secondsLeft)")
                        .font(.system(size: side * 0.3, weight: .bold).monospacedDigit())
                        .foregroundStyle(Color(palette.text))
                    Text(breath.stage.label)
                        .font(.system(size: side * 0.09, weight: .bold))
                        .foregroundStyle(Color(palette.look(breath.stage).label))
                }
                .shadow(color: palette.isDark ? Color(LookColor(hex: 0x0A0C28, alpha: 0.5)) : .clear, radius: 4, y: 1)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 320)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Oddech: \(breath.stage.label), \(breath.secondsLeft)")
        .accessibilityIdentifier("session.breath")
    }

    private func glow(side: Double) -> some View {
        ZStack {
            ForEach(BoxBreath.Stage.allCases, id: \.self) { stage in
                Circle()
                    .fill(RadialGradient(colors: [Color(palette.look(stage).fill).opacity(0.3), .clear], center: .center, startRadius: 0, endRadius: side * 0.62))
                    .opacity(stage == breath.stage ? 0.8 : 0)
                    .animation(Self.colorFade, value: breath.stage)
            }
        }
        .frame(width: side * 1.24, height: side * 1.24)
        .allowsHitTesting(false)
    }

    private func field(side: Double, line: Double) -> some View {
        ZStack {
            ForEach(BoxBreath.Stage.allCases, id: \.self) { stage in
                let color = Color(palette.look(stage).fill)
                Circle()
                    .fill(RadialGradient(stops: Palette.fieldStops.map { .init(color: color.opacity(palette.fieldStrength * $0.strength), location: $0.location) }, center: UnitPoint(x: 0.5, y: 0.45), startRadius: 0, endRadius: side * 0.46))
                    .opacity(stage == breath.stage ? 1 : 0)
                    .animation(Self.colorFade, value: breath.stage)
            }
            .blendMode(palette.isDark ? .screen : .normal)
            Circle()
                .stroke(Color(palette.look(.holdFull).stroke), lineWidth: line * 0.5)
                .opacity(breath.stage.isHold ? 1 : 0)
                .animation(Self.colorFade, value: breath.stage)
        }
        .padding(side * 0.08)
        .scaleEffect(breath.lungScale(reduceMotion: reduceMotion))
        .animation(reduceMotion ? nil : .linear(duration: 0.25), value: breath.fullness)
    }

    private func quarters(line: Double) -> some View {
        ZStack {
            Circle().stroke(Color(palette.track), lineWidth: line)
            ForEach(Array(BoxBreath.Stage.allCases.enumerated()), id: \.offset) { index, stage in
                Circle()
                    .trim(from: Double(index) / 4 + 0.012, to: Double(index + 1) / 4 - 0.012)
                    .stroke(Color(palette.look(stage).stroke), style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .opacity(stage == breath.stage ? 1 : 0.28)
                    .animation(Self.colorFade, value: breath.stage)
            }
        }
        .padding(line / 2)
    }
}

struct SmallPhaseRing: View {
    let remainingFraction: Double
    let color: Color
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            Circle().stroke(Color(palette.track), lineWidth: 6)
            Circle()
                .trim(from: 0, to: remainingFraction)
                .stroke(color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.25), value: remainingFraction)
        }
        .padding(3)
        .frame(width: 88, height: 88)
    }
}
