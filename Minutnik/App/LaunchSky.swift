import SwiftUI

struct LaunchSky: View {
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var start = Date()

    var body: some View {
        VStack(spacing: 18) {
            TimelineView(.animation(minimumInterval: 1 / Sky.framesPerSecond, paused: reduceMotion || scenePhase != .active)) { context in
                ConstellationMark(time: reduceMotion ? nil : context.date.timeIntervalSince(start))
            }
            .frame(width: 220, height: 220)
            Text("Minutnik")
                .font(.largeTitle.bold())
                .foregroundStyle(Color(palette.text))
            Text("Przygotowuję sesję…")
                .foregroundStyle(Color(palette.secondaryText))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(StarrySky())
        .accessibilityHidden(true)
    }
}

private struct ConstellationMark: View {
    let time: TimeInterval?
    @Environment(\.palette) private var palette

    var body: some View {
        Canvas { context, size in
            let unit = size.width / 220
            let center = CGPoint(x: 110 * unit, y: 110 * unit)
            let points = (0..<Constellation.starCount).map { index in
                let angle = Double(index) / Double(Constellation.starCount) * 2 * .pi - .pi / 2
                return CGPoint(x: center.x + 88 * unit * cos(angle), y: center.y + 88 * unit * sin(angle))
            }
            let exhale = palette.look(.exhale)
            let hold = palette.look(.holdFull)
            let outer = Path.circle(at: center, radius: 96 * unit)
            context.stroke(outer, with: .color(Color(palette.text).opacity(0.14)), style: StrokeStyle(lineWidth: 1.5, dash: [2, 7]))
            let middle = Path.circle(at: center, radius: 46 * unit * Constellation.centerScale(at: time))
            context.fill(middle, with: .color(Color(exhale.fill).opacity(0.25)))
            context.stroke(middle, with: .color(Color(exhale.label)), lineWidth: 1.2)
            for (index, point) in points.enumerated() {
                let next = points[(index + 1) % points.count]
                let drawn = Constellation.lineDrawn(index: index, at: time)
                var line = Path()
                line.move(to: point)
                line.addLine(to: CGPoint(x: point.x + (next.x - point.x) * drawn, y: point.y + (next.y - point.y) * drawn))
                context.stroke(line, with: .color(Color(exhale.label).opacity(0.9)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            }
            let core = palette.isDark ? LookColor(hex: 0xFFF6D8) : hold.label
            for (index, point) in points.enumerated() {
                let opacity = Constellation.starOpacity(index: index, at: time)
                let scale = 0.7 + 0.3 * (opacity - 0.2) / 0.8
                let halo = 8 * unit * scale
                let dot = (index.isMultiple(of: 2) ? 3.6 : 2.8) * unit * scale
                context.opacity = opacity
                context.fill(.circle(at: point, radius: halo), with: .color(Color(hold.fill).opacity(0.3)))
                context.fill(.circle(at: point, radius: dot), with: .color(Color(core)))
            }
        }
    }
}
