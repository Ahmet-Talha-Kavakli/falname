import UIKit
import CoreHaptics

/// Lightweight haptics helper. SwiftUI `.sensoryFeedback` covers most cases;
/// this provides bespoke CoreHaptics patterns for premium moments (card flip, reveal).
@MainActor
final class Haptics {
    static let shared = Haptics()
    private var engine: CHHapticEngine?

    private init() {
        prepareEngine()
    }

    private func prepareEngine() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        engine = try? CHHapticEngine()
        try? engine?.start()
        engine?.resetHandler = { [weak self] in try? self?.engine?.start() }
    }

    func light() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    func medium() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }

    /// A short transient + continuous "card flip" pattern.
    func cardFlip() {
        guard let engine,
              CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            medium(); return
        }
        let events: [CHHapticEvent] = [
            CHHapticEvent(eventType: .hapticTransient, parameters: [
                .init(parameterID: .hapticIntensity, value: 0.9),
                .init(parameterID: .hapticSharpness, value: 0.7)
            ], relativeTime: 0),
            CHHapticEvent(eventType: .hapticContinuous, parameters: [
                .init(parameterID: .hapticIntensity, value: 0.35),
                .init(parameterID: .hapticSharpness, value: 0.3)
            ], relativeTime: 0.05, duration: 0.25)
        ]
        if let pattern = try? CHHapticPattern(events: events, parameters: []),
           let player = try? engine.makePlayer(with: pattern) {
            try? player.start(atTime: 0)
        }
    }

    /// A slow swelling "reveal" used when a reading appears.
    func reveal() {
        guard let engine,
              CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            success(); return
        }
        let event = CHHapticEvent(eventType: .hapticContinuous, parameters: [
            .init(parameterID: .hapticIntensity, value: 0.5),
            .init(parameterID: .hapticSharpness, value: 0.2)
        ], relativeTime: 0, duration: 0.5)
        if let pattern = try? CHHapticPattern(events: [event], parameters: []),
           let player = try? engine.makePlayer(with: pattern) {
            try? player.start(atTime: 0)
        }
    }
}
