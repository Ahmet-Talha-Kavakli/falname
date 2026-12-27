import SwiftUI

/// Falname design system — dark, cinematic, restrained.
/// Deep near-black base with a cool/violet night undertone + ONE muted antique-gold accent.
/// Deliberately avoids neon, rainbow gradients and the generic-AI look.
enum Theme {

    // MARK: - Colors (defined in code so the package needs no asset catalog to compile)

    enum Colors {
        /// Base background — near-black with a faint cool violet undertone (the night sky).
        static let base = Color(red: 0.039, green: 0.039, blue: 0.063)      // #0A0A10
        /// Raised surface (cards).
        static let surface = Color(red: 0.071, green: 0.071, blue: 0.102)   // #12121A
        /// Higher raised surface (sheets, highlighted cards).
        static let surfaceRaised = Color(red: 0.110, green: 0.110, blue: 0.157) // #1C1C28

        /// The single precious accent — muted antique gold.
        static let accent = Color(red: 0.784, green: 0.663, blue: 0.416)    // #C8A96A
        /// Slightly deeper gold for pressed/gradient ends.
        static let accentDeep = Color(red: 0.639, green: 0.518, blue: 0.290) // #A3844A

        static let textPrimary = Color.white.opacity(0.95)
        static let textSecondary = Color.white.opacity(0.62)
        static let textTertiary = Color.white.opacity(0.40)

        static let hairline = Color.white.opacity(0.08)

        /// Soft, low-saturation success / warning used sparingly inside readings.
        static let positive = Color(red: 0.51, green: 0.78, blue: 0.62)
        static let caution = Color(red: 0.86, green: 0.66, blue: 0.42)
    }

    // MARK: - Typography
    // Body / UI: SF Pro. Mystical headers: New York (Apple's own serif) — editorial gravitas, no licensing.

    enum Typeface {
        static func serifLargeTitle() -> Font { .system(.largeTitle, design: .serif).weight(.semibold) }
        static func serifTitle() -> Font { .system(.title, design: .serif).weight(.semibold) }
        static func serifTitle2() -> Font { .system(.title2, design: .serif).weight(.medium) }
        static func serifHeadline() -> Font { .system(.title3, design: .serif).weight(.medium) }
    }

    // MARK: - Layout
    enum Metrics {
        static let cornerRadius: CGFloat = 22
        static let cornerRadiusSmall: CGFloat = 14
        static let cardPadding: CGFloat = 18
        static let screenPadding: CGFloat = 20
        static let spacing: CGFloat = 16
    }

    // MARK: - Gradients
    static var accentGradient: LinearGradient {
        LinearGradient(
            colors: [Colors.accent, Colors.accentDeep],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    /// Very slow, low-contrast background wash — the "night sky" depth.
    static var nightGradient: RadialGradient {
        RadialGradient(
            colors: [
                Color(red: 0.10, green: 0.09, blue: 0.16),
                Colors.base
            ],
            center: .top, startRadius: 0, endRadius: 700
        )
    }
}

// MARK: - Reusable view modifiers

extension View {
    /// Standard screen background: night gradient + starfield, edge to edge.
    func falnameBackground() -> some View {
        self.background(
            ZStack {
                Theme.Colors.base.ignoresSafeArea()
                Theme.nightGradient.ignoresSafeArea()
                StarfieldBackground().ignoresSafeArea().opacity(0.7)
            }
        )
    }

    /// Cinematic card surface: thin material over the dark base with a hairline border.
    func glassCard(padding: CGFloat = Theme.Metrics.cardPadding) -> some View {
        self
            .padding(padding)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                    .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
            )
    }
}
