import Foundation
import SwiftUI

/// Tracks the user's daily reading streak — a proven retention/habit lever.
/// "Falname ile 7 gündür birliktesin 🔥" creates a return reason.
@Observable
@MainActor
final class StreakManager {
    private let defaults = UserDefaults.standard
    private let countKey = "falname.streak.count"
    private let lastDayKey = "falname.streak.lastDay"
    private let bestKey = "falname.streak.best"

    private(set) var current: Int
    private(set) var best: Int

    init() {
        self.current = defaults.integer(forKey: countKey)
        self.best = defaults.integer(forKey: bestKey)
        normalizeIfBroken()
    }

    /// Call whenever the user completes a reading. Advances or resets the streak.
    func registerActivity() {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())

        if let last = defaults.object(forKey: lastDayKey) as? Date {
            let lastDay = cal.startOfDay(for: last)
            if cal.isDate(lastDay, inSameDayAs: today) {
                return // already counted today
            }
            let diff = cal.dateComponents([.day], from: lastDay, to: today).day ?? 99
            current = (diff == 1) ? current + 1 : 1
        } else {
            current = 1
        }

        defaults.set(today, forKey: lastDayKey)
        defaults.set(current, forKey: countKey)
        if current > best {
            best = current
            defaults.set(best, forKey: bestKey)
        }
    }

    /// If the user missed a day, the streak is broken — reflect that on launch.
    private func normalizeIfBroken() {
        guard let last = defaults.object(forKey: lastDayKey) as? Date else {
            current = 0
            return
        }
        let cal = Calendar.current
        let diff = cal.dateComponents([.day], from: cal.startOfDay(for: last), to: cal.startOfDay(for: Date())).day ?? 0
        if diff > 1 {
            current = 0
            defaults.set(0, forKey: countKey)
        }
    }

    var activeToday: Bool {
        guard let last = defaults.object(forKey: lastDayKey) as? Date else { return false }
        return Calendar.current.isDateInToday(last)
    }
}
