import SwiftUI

/// A subtle, performant starfield drawn with Canvas. Low-contrast, slow twinkle —
/// ambiance, not a screensaver. Stars are deterministic per-instance so they don't
/// jump on redraw.
struct StarfieldBackground: View {
    private let stars: [Star]

    init(count: Int = 70) {
        var generator = SeededGenerator(seed: 42)
        self.stars = (0..<count).map { _ in
            Star(
                x: Double.random(in: 0...1, using: &generator),
                y: Double.random(in: 0...1, using: &generator),
                radius: Double.random(in: 0.4...1.6, using: &generator),
                baseOpacity: Double.random(in: 0.15...0.6, using: &generator),
                phase: Double.random(in: 0...(2 * .pi), using: &generator),
                speed: Double.random(in: 0.3...1.1, using: &generator)
            )
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                for star in stars {
                    let twinkle = 0.5 + 0.5 * sin(t * star.speed + star.phase)
                    let opacity = star.baseOpacity * (0.4 + 0.6 * twinkle)
                    let rect = CGRect(
                        x: star.x * size.width,
                        y: star.y * size.height,
                        width: star.radius * 2,
                        height: star.radius * 2
                    )
                    context.fill(
                        Path(ellipseIn: rect),
                        with: .color(.white.opacity(opacity))
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .drawingGroup()
    }

    private struct Star {
        let x, y, radius, baseOpacity, phase, speed: Double
    }
}

/// Tiny deterministic RNG so the starfield is stable across redraws (avoids Math.random-style jitter).
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { self.state = seed &* 0x9E3779B97F4A7C15 &+ 1 }
    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}

#Preview {
    ZStack {
        Theme.Colors.base
        StarfieldBackground()
    }
    .ignoresSafeArea()
}
