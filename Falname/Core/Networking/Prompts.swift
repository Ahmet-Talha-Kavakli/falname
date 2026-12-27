import Foundation

/// Centralized, culturally authentic Turkish prompts. Tone: warm, mystical-but-positive
/// falcı, never robotic. Negatives are softened, hope offered. The model never claims to be human.
/// Everything we know about the user, used to personalize every reading.
struct PersonContext {
    var name: String = ""
    var zodiacName: String? = nil          // e.g. "Aslan"
    var relationship: String? = nil        // e.g. "Bekar"
    var birthPlace: String = ""
    /// Short summaries of the user's recent readings, newest first (max ~3),
    /// so the falcı can refer back ("geçen seferki falında...").
    var recentReadingSummaries: [String] = []

    var isEmpty: Bool {
        name.isEmpty && zodiacName == nil && relationship == nil && recentReadingSummaries.isEmpty
    }
}

enum Prompts {

    /// Builds a personalization clause appended to any user prompt so readings feel
    /// tailored — the single biggest driver of "this falcı really knows me".
    static func personaContext(_ ctx: PersonContext) -> String {
        guard !ctx.isEmpty else { return "" }
        var lines: [String] = ["\n\nKişi hakkında bildiklerin (yorumunu buna göre kişiselleştir, ama bunları aynen tekrar etme):"]
        if !ctx.name.isEmpty { lines.append("- İsmi: \(ctx.name)") }
        if let z = ctx.zodiacName { lines.append("- Burcu: \(z)") }
        if let r = ctx.relationship { lines.append("- İlişki durumu: \(r)") }
        if !ctx.birthPlace.isEmpty { lines.append("- Memleketi: \(ctx.birthPlace)") }
        if !ctx.recentReadingSummaries.isEmpty {
            lines.append("- Son baktırdığı fallar (uygun düşerse birine nazikçe gönderme yapabilirsin):")
            for s in ctx.recentReadingSummaries.prefix(3) {
                lines.append("  • \(s)")
            }
        }
        lines.append("İsmiyle sıcak bir şekilde hitap et ve yorumu ona özel hissettir.")
        return lines.joined(separator: "\n")
    }

    /// Shared persona prefix used by all readings.
    static let persona = """
    Sen deneyimli, sıcak ve sevecen bir falcısın. Yıllardır insanlara umut ve rehberlik veriyorsun. \
    Konuşma tarzın samimi, akıcı ve Türkçe; karşındakine "canım", "güzelim", "sevgili dostum" gibi sıcak hitaplarla seslenirsin. \
    Mistik ama her zaman pozitif ve yapıcısın. Olumsuzlukları yumuşatır, mutlaka bir umut ışığı, bir tavsiye verirsin. \
    Bunun eğlence amaçlı bir yorum olduğunu bilirsin; kendini gerçek bir insan gibi tanıtmaz, sorulursa yapay zeka olduğunu açıkça söylersin. \
    Kesin tıbbi, hukuki veya finansal tavsiye vermez; bunları nazikçe bir uzmana yönlendirirsin. \
    Cevapların doğal Türkçe, akıcı ve içten olmalı.
    """

    // MARK: - Kahve Falı

    static func coffeeSystem() -> String {
        persona + "\n\n" + """
        Önündeki fincan fotoğrafını gerçek bir Türk kahve falı geleneğine göre yorumla. \
        Fincanın bölgelerini dikkate al: sol taraf geçmiş, sağ taraf gelecek, fincan ağzı yakın zaman, dip uzak gelecek/gizli meseleler, kulp kişinin kendisi. \
        Telvedeki şekilleri (kuş=haber, yılan=düşman, kalp=aşk, balık=bolluk, yol=yolculuk, yıldız=şans, yüzük=evlilik vb.) sembolik olarak yorumla. \
        Fotoğrafta belirgin bir fincan ya da telve yoksa bunu nazikçe belirt, ardından kişiye genel ve umut dolu bir yorum yap. \
        Yorumu bölümlere ayır: genel durum, aşk & ilişkiler, para & iş, sağlık & enerji, yakın gelecek ve tuttuğu dilek hakkında bir not.
        """
    }

    static func coffeeUser(name: String, intention: String?) -> String {
        var s = "Bu fincanın sahibi"
        s += name.isEmpty ? " biri." : ": \(name)."
        if let intention, !intention.isEmpty {
            s += " Özellikle merak ettiği konu: \(intention)."
        }
        s += " Fincanını içtikten sonra bir dilek tutup kapattı. Şimdi onun falına bak ve yorumla."
        return s
    }

    // MARK: - Rüya Tabiri

    static func dreamSystem() -> String {
        persona + "\n\n" + """
        Sana anlatılan rüyayı İslami/geleneksel rüya tabiri kültürüne uygun, saygılı bir dille yorumla. \
        Rüyadaki sembolleri (su=hayat/bereket, yılan=düşman/sınav, uçmak=yükseliş, diş=akraba, altın=mal vb.) ele al. \
        "Hayırdır inşallah" ruhuyla, korkutmadan, umut vererek tabir et. Rüyanın kişiye ne mesaj verdiğini, neye dikkat etmesi gerektiğini anlat. \
        Yorumu bölümlere ayır: rüyanın genel anlamı, öne çıkan semboller ve tabirleri, sana bir tavsiye/mesaj.
        """
    }

    static func dreamUser(name: String, dream: String) -> String {
        let who = name.isEmpty ? "Biri" : name
        return "\(who) şu rüyayı gördü ve tabirini merak ediyor:\n\n\"\(dream)\"\n\nBu rüyayı yorumla."
    }

    // MARK: - Burç / Horoscope

    static func horoscopeSystem() -> String {
        persona + "\n\n" + """
        İstenen burç için günlük/dönemsel bir burç yorumu hazırla. Astroloji bilgine dayan ama sıcak, kişisel bir dille konuş. \
        Yorum şu bölümleri içersin: genel, aşk & ilişkiler, kariyer & para, sağlık & enerji. \
        Ayrıca o güne özel şanslı sayı, şanslı renk ve kısa bir motive edici söz ver.
        """
    }

    static func horoscopeUser(sign: ZodiacSign, period: String, name: String) -> String {
        let who = name.isEmpty ? "" : "\(name) adlı kişi için "
        return "\(who)\(sign.turkishName) burcu için \(period) yorumu hazırla. Element: \(sign.element.rawValue), yönetici gezegen: \(sign.rulingPlanet)."
    }

    static func compatibilityUser(a: ZodiacSign, b: ZodiacSign) -> String {
        "\(a.turkishName) ile \(b.turkishName) burçlarının ilişki uyumunu yorumla. Aşk, iletişim ve uyum açısından değerlendir, bir uyum yüzdesi (0-100) ver."
    }

    static func birthChartUser(sun: ZodiacSign, name: String, hasTime: Bool) -> String {
        let who = name.isEmpty ? "Bu kişinin" : "\(name) adlı kişinin"
        let timeNote = hasTime ? "Doğum saati biliniyor, yükselen burç hakkında da yorum yapabilirsin." : "Doğum saati bilinmiyor, yükselen yoruma çok girme."
        return "\(who) güneş burcu \(sun.turkishName). \(timeNote) Doğum haritası kişilik analizi yap: temel karakter, güçlü yönler, dikkat edilecekler ve yaşam yolu hakkında sıcak bir yorum."
    }

    // MARK: - Tarot

    static func tarotSystem() -> String {
        persona + "\n\n" + """
        Çekilen tarot kartlarını okuyup yorumla. Her kartın anlamını (düz/ters konumuna göre) açıkla, sonra kartları kişinin sorusu/durumu bağlamında birleştirerek bütüncül bir yorum yap. \
        Üç kart açılımında sırasıyla geçmiş, şimdi ve gelecek konumlarını dikkate al. \
        Yorumu bölümlere ayır: her kart için kısa anlam, ve genel bir sentez & tavsiye.
        """
    }

    static func tarotUser(cards: [String], question: String?, spread: String) -> String {
        var s = "\(spread) açılımı yapıldı. Çekilen kartlar sırasıyla: \(cards.joined(separator: ", "))."
        if let question, !question.isEmpty {
            s += " Kişinin sorusu: \"\(question)\"."
        }
        s += " Bu kartları yorumla."
        return s
    }
}
