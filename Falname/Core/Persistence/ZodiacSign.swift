import Foundation

/// The 12 zodiac signs with Turkish names, date ranges, elements and ruling planets.
enum ZodiacSign: String, Codable, CaseIterable, Identifiable {
    case aries, taurus, gemini, cancer, leo, virgo
    case libra, scorpio, sagittarius, capricorn, aquarius, pisces

    var id: String { rawValue }

    var turkishName: String {
        switch self {
        case .aries: "Koç"
        case .taurus: "Boğa"
        case .gemini: "İkizler"
        case .cancer: "Yengeç"
        case .leo: "Aslan"
        case .virgo: "Başak"
        case .libra: "Terazi"
        case .scorpio: "Akrep"
        case .sagittarius: "Yay"
        case .capricorn: "Oğlak"
        case .aquarius: "Kova"
        case .pisces: "Balık"
        }
    }

    /// SF Symbol per sign (zodiac glyphs exist in SF Symbols).
    var symbolName: String {
        switch self {
        case .aries: "aries"
        case .taurus: "taurus"
        case .gemini: "gemini"
        case .cancer: "cancer"
        case .leo: "leo"
        case .virgo: "virgo"
        case .libra: "libra"
        case .scorpio: "scorpius"
        case .sagittarius: "sagittarius"
        case .capricorn: "capricorn"
        case .aquarius: "aquarius"
        case .pisces: "pisces"
        }
    }

    enum Element: String { case fire = "Ateş", earth = "Toprak", air = "Hava", water = "Su" }

    var element: Element {
        switch self {
        case .aries, .leo, .sagittarius: .fire
        case .taurus, .virgo, .capricorn: .earth
        case .gemini, .libra, .aquarius: .air
        case .cancer, .scorpio, .pisces: .water
        }
    }

    var rulingPlanet: String {
        switch self {
        case .aries: "Mars"
        case .taurus: "Venüs"
        case .gemini: "Merkür"
        case .cancer: "Ay"
        case .leo: "Güneş"
        case .virgo: "Merkür"
        case .libra: "Venüs"
        case .scorpio: "Plüton"
        case .sagittarius: "Jüpiter"
        case .capricorn: "Satürn"
        case .aquarius: "Uranüs"
        case .pisces: "Neptün"
        }
    }

    var dateRangeText: String {
        switch self {
        case .aries: "21 Mart – 19 Nisan"
        case .taurus: "20 Nisan – 20 Mayıs"
        case .gemini: "21 Mayıs – 20 Haziran"
        case .cancer: "21 Haziran – 22 Temmuz"
        case .leo: "23 Temmuz – 22 Ağustos"
        case .virgo: "23 Ağustos – 22 Eylül"
        case .libra: "23 Eylül – 22 Ekim"
        case .scorpio: "23 Ekim – 21 Kasım"
        case .sagittarius: "22 Kasım – 21 Aralık"
        case .capricorn: "22 Aralık – 19 Ocak"
        case .aquarius: "20 Ocak – 18 Şubat"
        case .pisces: "19 Şubat – 20 Mart"
        }
    }

    /// Derive a sign from a birth date (month/day).
    static func from(date: Date, calendar: Calendar = .current) -> ZodiacSign? {
        let comps = calendar.dateComponents([.month, .day], from: date)
        guard let m = comps.month, let d = comps.day else { return nil }
        switch (m, d) {
        case (3, 21...), (4, ...19): return .aries
        case (4, 20...), (5, ...20): return .taurus
        case (5, 21...), (6, ...20): return .gemini
        case (6, 21...), (7, ...22): return .cancer
        case (7, 23...), (8, ...22): return .leo
        case (8, 23...), (9, ...22): return .virgo
        case (9, 23...), (10, ...22): return .libra
        case (10, 23...), (11, ...21): return .scorpio
        case (11, 22...), (12, ...21): return .sagittarius
        case (12, 22...), (1, ...19): return .capricorn
        case (1, 20...), (2, ...18): return .aquarius
        case (2, 19...), (3, ...20): return .pisces
        default: return nil
        }
    }
}
