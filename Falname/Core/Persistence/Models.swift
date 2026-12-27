import Foundation
import SwiftData
import SwiftUI

// MARK: - Reading type

enum ReadingType: String, Codable, CaseIterable, Identifiable {
    case coffee
    case dream
    case horoscope
    case tarot

    var id: String { rawValue }

    var title: String {
        switch self {
        case .coffee: "Kahve Falı"
        case .dream: "Rüya Yorumu"
        case .horoscope: "Burç"
        case .tarot: "Tarot"
        }
    }

    var icon: String {
        switch self {
        case .coffee: "cup.and.saucer.fill"
        case .dream: "moon.stars.fill"
        case .horoscope: "sparkles"
        case .tarot: "rectangle.portrait.on.rectangle.portrait.angled.fill"
        }
    }

    var subtitle: String {
        switch self {
        case .coffee: "Fincanının sırrını çöz"
        case .dream: "Rüyanın anlamını keşfet"
        case .horoscope: "Yıldızların mesajını al"
        case .tarot: "Kartların rehberliği"
        }
    }
}

// MARK: - Persisted reading (SwiftData)

@Model
final class Reading {
    var id: UUID
    /// Stored as raw string for SwiftData stability.
    var typeRaw: String
    var createdAt: Date
    /// Short title shown in history (e.g. "Aşk falı", "Üç Kart Açılımı").
    var titleText: String
    /// The user-facing prompt/context (dream text, question, etc.).
    var inputText: String
    /// The full interpretation returned by the AI.
    var interpretation: String
    /// Optional structured JSON (sections, symbols, cards) for rich rendering.
    var structuredJSON: String?
    /// Cup photo / supporting image, stored externally to keep the DB light.
    @Attribute(.externalStorage) var imageData: Data?
    var isFavorite: Bool

    var type: ReadingType { ReadingType(rawValue: typeRaw) ?? .coffee }

    init(
        id: UUID = UUID(),
        type: ReadingType,
        createdAt: Date = .now,
        titleText: String,
        inputText: String = "",
        interpretation: String,
        structuredJSON: String? = nil,
        imageData: Data? = nil,
        isFavorite: Bool = false
    ) {
        self.id = id
        self.typeRaw = type.rawValue
        self.createdAt = createdAt
        self.titleText = titleText
        self.inputText = inputText
        self.interpretation = interpretation
        self.structuredJSON = structuredJSON
        self.imageData = imageData
        self.isFavorite = isFavorite
    }
}

// MARK: - User profile (single row)

@Model
final class UserProfile {
    var id: UUID
    var name: String
    var birthDate: Date?
    var birthTime: Date?
    var birthPlace: String
    /// Stored zodiac raw value; derived from birthDate when set.
    var zodiacRaw: String?
    var relationshipStatusRaw: String
    /// Onboarding completion flag.
    var hasOnboarded: Bool
    var createdAt: Date

    var zodiac: ZodiacSign? {
        if let zodiacRaw { return ZodiacSign(rawValue: zodiacRaw) }
        if let birthDate { return ZodiacSign.from(date: birthDate) }
        return nil
    }

    init(
        id: UUID = UUID(),
        name: String = "",
        birthDate: Date? = nil,
        birthTime: Date? = nil,
        birthPlace: String = "",
        relationshipStatusRaw: String = RelationshipStatus.single.rawValue,
        hasOnboarded: Bool = false,
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.birthDate = birthDate
        self.birthTime = birthTime
        self.birthPlace = birthPlace
        self.zodiacRaw = birthDate.flatMap { ZodiacSign.from(date: $0)?.rawValue }
        self.relationshipStatusRaw = relationshipStatusRaw
        self.hasOnboarded = hasOnboarded
        self.createdAt = createdAt
    }
}

enum RelationshipStatus: String, Codable, CaseIterable, Identifiable {
    case single, relationship, married, complicated
    var id: String { rawValue }
    var label: String {
        switch self {
        case .single: "Bekar"
        case .relationship: "İlişkisi var"
        case .married: "Evli"
        case .complicated: "Karmaşık"
        }
    }
}
