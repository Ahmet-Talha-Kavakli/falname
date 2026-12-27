import Foundation
import SwiftData

extension PersonContext {
    /// Build a personalization context from the stored profile and recent readings.
    @MainActor
    static func build(profile: UserProfile?, recent: [Reading], excluding type: ReadingType? = nil) -> PersonContext {
        var ctx = PersonContext()
        if let profile {
            ctx.name = profile.name.trimmingCharacters(in: .whitespaces)
            ctx.zodiacName = profile.zodiac?.turkishName
            ctx.relationship = RelationshipStatus(rawValue: profile.relationshipStatusRaw)?.label
            ctx.birthPlace = profile.birthPlace
        }
        // Summarize up to 3 recent readings (optionally skip the current type to avoid echo).
        ctx.recentReadingSummaries = recent
            .filter { type == nil || $0.type != type }
            .prefix(3)
            .map { reading in
                let snippet = reading.interpretation
                    .replacingOccurrences(of: "\n", with: " ")
                    .prefix(90)
                return "\(reading.type.title): \(snippet)…"
            }
        return ctx
    }
}
