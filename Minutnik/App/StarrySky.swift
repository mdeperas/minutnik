import SwiftUI

struct StarrySky: View {
    var still = false
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            LinearGradient(stops: palette.sky.map { .init(color: Color($0.color), location: $0.location) }, startPoint: .top, endPoint: .bottom)
            switch palette {
            case .night:
                streaks
                FixedStars()
                moving { TwinklingStars(time: $0) }
            case .dawn:
                sun
                moving { DriftingClouds(time: $0) }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func moving(_ layer: @escaping (TimeInterval?) -> some View) -> some View {
        TimelineView(.animation(minimumInterval: 1 / Sky.framesPerSecond, paused: still || reduceMotion || scenePhase != .active)) { context in
            layer(reduceMotion ? nil : context.date.timeIntervalSinceReferenceDate)
        }
    }

    private var streaks: some View {
        ZStack {
            LinearGradient(colors: [Color(Sky.warmStreak), .clear], startPoint: .topTrailing, endPoint: UnitPoint(x: 0.62, y: 0.42))
            LinearGradient(colors: [Color(Sky.coolStreak), .clear], startPoint: .topLeading, endPoint: UnitPoint(x: 0.38, y: 0.42))
        }
    }

    private var sun: some View {
        GeometryReader { geometry in
            Circle()
                .fill(RadialGradient(stops: [
                    .init(color: Color(Sky.sunCore), location: 0),
                    .init(color: Color(Sky.sunHalo), location: 0.35),
                    .init(color: .clear, location: 0.68),
                ], center: .center, startRadius: 0, endRadius: 190))
                .frame(width: 380, height: 380)
                .position(x: geometry.size.width - 60, y: 100)
        }
    }
}

private struct FixedStars: View {
    var body: some View {
        Canvas { context, size in
            for tile in Sky.fixedStars {
                for left in stride(from: 0.0, to: size.width, by: tile.repeatX) {
                    for top in stride(from: 0.0, to: size.height, by: tile.repeatY) {
                        let dot = Path.circle(at: CGPoint(x: left + tile.x, y: top + tile.y), radius: tile.diameter / 2)
                        context.fill(dot, with: .color(Color(tile.color)))
                    }
                }
            }
        }
    }
}

private struct TwinklingStars: View {
    let time: TimeInterval?

    var body: some View {
        Canvas { context, size in
            for star in Sky.twinkles {
                let opacity = Sky.twinkleOpacity(at: time, delay: star.delay)
                let diameter = 3 * Sky.twinkleScale(opacity: opacity)
                let color = star.golden ? Sky.goldenTwinkle : Sky.whiteTwinkle
                context.opacity = opacity
                context.fill(.circle(at: CGPoint(x: star.x * size.width, y: star.y * size.height), radius: diameter / 2), with: .color(Color(color)))
            }
        }
    }
}

private struct DriftingClouds: View {
    let time: TimeInterval?

    var body: some View {
        Canvas { context, size in
            context.opacity = 0.75
            for cloud in Sky.clouds {
                let height = cloud.width * 50 / 120
                let origin = CGPoint(x: Sky.cloudX(cloud, at: time) * size.width, y: cloud.y * size.height)
                context.fill(Self.shape(in: CGRect(origin: origin, size: CGSize(width: cloud.width, height: height))), with: .color(.white))
            }
        }
    }

    private static func shape(in rect: CGRect) -> Path {
        let unit = rect.width / 120
        func circle(_ x: Double, _ y: Double, _ radius: Double) -> Path {
            .circle(at: CGPoint(x: rect.minX + x * unit, y: rect.minY + y * unit), radius: radius * unit)
        }
        var path = Path()
        path.addRoundedRect(in: CGRect(x: rect.minX + 7 * unit, y: rect.minY + 20 * unit, width: 106 * unit, height: 26 * unit),
                            cornerSize: CGSize(width: 13 * unit, height: 13 * unit))
        path.addPath(circle(36, 24, 14))
        path.addPath(circle(62, 20, 18))
        path.addPath(circle(92, 30, 14))
        return path
    }
}

extension Path {
    static func circle(at center: CGPoint, radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
    }
}
