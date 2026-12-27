import SwiftUI

/// Self-contained copies of the few constants the widget needs, so the extension
/// stays decoupled from the app target. Kept intentionally small.

enum WidgetTheme {
    static let base = Color(red: 0.039, green: 0.039, blue: 0.063)
    static let surface = Color(red: 0.071, green: 0.071, blue: 0.102)
    static let accent = Color(red: 0.784, green: 0.663, blue: 0.416)
    static let textPrimary = Color.white.opacity(0.95)
    static let textSecondary = Color.white.opacity(0.62)
}

/// A daily-rotating tarot card name for the tarot widget (no AI call in the widget).
enum WidgetTarot {
    static let cards: [(name: String, symbol: String, message: String)] = [
        ("Yıldız", "star", "Umut ve yenilenme günü."),
        ("Güneş", "sun.max", "Aydınlık ve başarı seninle."),
        ("Dünya", "globe.europe.africa", "Tamamlanma ve ödül zamanı."),
        ("Kader Çarkı", "circle.hexagongrid", "Şans kapını çalıyor."),
        ("Güç", "flame", "İçindeki cesareti hatırla."),
        ("İmparatoriçe", "crown", "Bolluk ve şefkat günü."),
        ("Aşıklar", "heart", "Kalbinin sesini dinle."),
        ("Büyücü", "wand.and.stars", "İrade ve fırsat bir arada.")
    ]

    /// Pick a card deterministically from the day of year so it changes daily.
    static func card(for date: Date) -> (name: String, symbol: String, message: String) {
        let day = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        return cards[day % cards.count]
    }
}

/// Daily zodiac short message for the horoscope widget.
enum WidgetHoroscope {
    static let signs: [(tr: String, symbol: String)] = [
        ("Koç", "aries"), ("Boğa", "taurus"), ("İkizler", "gemini"),
        ("Yengeç", "cancer"), ("Aslan", "leo"), ("Başak", "virgo"),
        ("Terazi", "libra"), ("Akrep", "scorpius"), ("Yay", "sagittarius"),
        ("Oğlak", "capricorn"), ("Kova", "aquarius"), ("Balık", "pisces")
    ]

    static let messages = [
        "Bugün yıldızlar senden yana.",
        "İçindeki sese güven, doğru yoldasın.",
        "Beklenmedik güzel bir haber yolda.",
        "Sabrın bugün ödüllendirilecek.",
        "Kalbini açık tut, sevgi yakınında.",
        "Yeni bir kapı aralanıyor.",
        "Enerjin yüksek, fırsatları yakala."
    ]

    static func message(for date: Date) -> String {
        let day = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        return messages[day % messages.count]
    }
}
