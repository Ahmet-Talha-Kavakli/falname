import SwiftUI

// MARK: - Primary CTA button

struct PrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var isLoading: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView().tint(Theme.Colors.base)
                } else if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title).fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .foregroundStyle(Theme.Colors.base)
            .background(Theme.accentGradient, in: RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous))
        }
        .disabled(isLoading)
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .medium), trigger: isLoading)
    }
}

// MARK: - Secondary / ghost button

struct GhostButton: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title).fontWeight(.medium)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .foregroundStyle(Theme.Colors.textPrimary)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                    .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Section header

struct SectionHeader: View {
    let title: String
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .foregroundStyle(Theme.Colors.accent)
                    .font(.subheadline)
            }
            Text(title)
                .font(Theme.Typeface.serifHeadline())
                .foregroundStyle(Theme.Colors.textPrimary)
            Spacer()
        }
    }
}

// MARK: - Shimmer loading placeholder

struct ShimmerView: View {
    @State private var phase: CGFloat = -1
    var height: CGFloat = 16

    var body: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(Theme.Colors.surface)
            .frame(height: height)
            .overlay(
                GeometryReader { geo in
                    LinearGradient(
                        colors: [.clear, Theme.Colors.accent.opacity(0.18), .clear],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: geo.size.width * 0.5)
                    .offset(x: geo.size.width * phase)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .onAppear {
                withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) {
                    phase = 2
                }
            }
    }
}

/// A multi-line shimmer block used while a reading is being generated.
struct ReadingSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ShimmerView(height: 22).frame(width: 180)
            ForEach(0..<5, id: \.self) { i in
                ShimmerView(height: 14)
                    .frame(width: i == 4 ? 140 : nil)
            }
        }
        .glassCard()
    }
}

// MARK: - Empty state

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(Theme.Colors.accent.opacity(0.8))
                .symbolEffect(.pulse)
            Text(title)
                .font(Theme.Typeface.serifTitle2())
                .foregroundStyle(Theme.Colors.textPrimary)
            Text(message)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .padding(40)
    }
}

// MARK: - Token / credit badge

struct TokenBadge: View {
    let count: Int
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "sparkle")
                .font(.caption2)
            Text("\(count)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
        .foregroundStyle(Theme.Colors.accent)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Theme.Colors.accent.opacity(0.12), in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.Colors.accent.opacity(0.25), lineWidth: 1))
    }
}
