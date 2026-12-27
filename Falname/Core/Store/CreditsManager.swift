import Foundation
import SwiftUI

/// Manages the user's credit (jeton) balance and the daily-free-reading allowance.
/// Transparent by design: one free reading per day, then a credit is spent — the app's
/// trust-first differentiator versus the predatory market leaders.
@Observable
@MainActor
final class CreditsManager {
    private let defaults = UserDefaults.standard
    private let creditsKey = "falname.credits"
    private let lastFreeKey = "falname.lastFreeReading"
    private let freeGrantedKey = "falname.welcomeGranted"

    /// Welcome bonus on first launch (acquisition hook).
    static let welcomeBonus = 5

    private(set) var credits: Int {
        didSet { defaults.set(credits, forKey: creditsKey) }
    }

    init() {
        self.credits = defaults.integer(forKey: creditsKey)
        if !defaults.bool(forKey: freeGrantedKey) {
            credits += Self.welcomeBonus
            defaults.set(true, forKey: freeGrantedKey)
        }
    }

    /// Whether a free daily reading is still available today.
    var freeReadingAvailable: Bool {
        guard let last = defaults.object(forKey: lastFreeKey) as? Date else { return true }
        return !Calendar.current.isDateInToday(last)
    }

    /// True if the user can start a reading right now (free slot or credits).
    var canRead: Bool { freeReadingAvailable || credits > 0 }

    /// What a successful consume drew from, so it can be precisely refunded on failure.
    enum Charge: Equatable {
        case free   // used the daily free slot
        case credit // spent one jeton
    }

    /// Tracks the previous free-reading date so a refund can restore it exactly.
    private var lastFreeBeforeConsume: Date?

    /// Consume one reading. Prefers the free daily slot, else spends a credit.
    /// Returns a `Charge` token (nil if nothing could be consumed) — pass it to
    /// `refund(_:)` if the reading ultimately fails so the user isn't charged.
    func consumeReading() -> Charge? {
        if freeReadingAvailable {
            lastFreeBeforeConsume = defaults.object(forKey: lastFreeKey) as? Date
            defaults.set(Date(), forKey: lastFreeKey)
            return .free
        }
        if credits > 0 {
            credits -= 1
            return .credit
        }
        return nil
    }

    /// Reverse a previously consumed reading (call when the AI request fails).
    func refund(_ charge: Charge?) {
        guard let charge else { return }
        switch charge {
        case .free:
            // Restore the prior free-reading marker (or clear it) so today's free slot returns.
            if let prior = lastFreeBeforeConsume {
                defaults.set(prior, forKey: lastFreeKey)
            } else {
                defaults.removeObject(forKey: lastFreeKey)
            }
        case .credit:
            credits += 1
        }
    }

    func add(_ amount: Int) {
        credits += amount
    }
}
