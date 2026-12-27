import Foundation

/// A tarot card (Major Arcana), with Turkish name and upright/reversed meanings.
struct TarotCard: Identifiable, Hashable {
    let id: Int           // 0...21
    let turkishName: String
    let englishName: String
    let uprightMeaning: String
    let reversedMeaning: String
    /// SF Symbol used as the card's emblem (curated fallback if art is missing).
    let symbol: String

    /// Asset-catalog name for the AI-generated card art (e.g. "tarot_00").
    var imageName: String { String(format: "Tarot/tarot_%02d", id) }

    /// The shared ornate card back.
    static let backImageName = "Tarot/tarot_back"
}

/// A drawn card: the card + whether it landed reversed + its spread position label.
struct DrawnCard: Identifiable, Hashable {
    let card: TarotCard
    let isReversed: Bool
    let positionLabel: String
    var id: String { "\(card.id)-\(positionLabel)" }

    var displayName: String {
        card.turkishName + (isReversed ? " (Ters)" : "")
    }
    var meaning: String {
        isReversed ? card.reversedMeaning : card.uprightMeaning
    }
}

enum TarotSpread: String, CaseIterable, Identifiable {
    case single = "Tek Kart"
    case three = "Üç Kart"

    var id: String { rawValue }
    var cardCount: Int { self == .single ? 1 : 3 }
    var positions: [String] {
        switch self {
        case .single: ["Günün Kartı"]
        case .three: ["Geçmiş", "Şimdi", "Gelecek"]
        }
    }
    var subtitle: String {
        switch self {
        case .single: "Tek bir soruya net cevap"
        case .three: "Geçmiş · Şimdi · Gelecek"
        }
    }
}

enum TarotDeck {
    /// The 22 Major Arcana with Turkish names and meanings.
    static let majorArcana: [TarotCard] = [
        .init(id: 0, turkishName: "Deli", englishName: "The Fool",
              uprightMeaning: "Yeni başlangıç, masumiyet, cesur bir adım ve özgürlük.",
              reversedMeaning: "Düşüncesizlik, gereksiz risk, kararsızlık ve naiflik.",
              symbol: "figure.walk"),
        .init(id: 1, turkishName: "Büyücü", englishName: "The Magician",
              uprightMeaning: "Güç, yaratıcılık, fırsat, irade ve beceri seninle.",
              reversedMeaning: "Dağınık enerji, kullanılmayan potansiyel, manipülasyon.",
              symbol: "wand.and.stars"),
        .init(id: 2, turkishName: "Azize", englishName: "The High Priestess",
              uprightMeaning: "Sezgi, gizem, iç ses ve derin bilgelik.",
              reversedMeaning: "Sezgini bastırma, içe kapanma, açığa çıkan sırlar.",
              symbol: "moon.stars"),
        .init(id: 3, turkishName: "İmparatoriçe", englishName: "The Empress",
              uprightMeaning: "Bereket, şefkat, bolluk ve doğurganlık enerjisi.",
              reversedMeaning: "Tıkanmışlık, öz bakım eksikliği, yaratıcılık blokajı.",
              symbol: "crown"),
        .init(id: 4, turkishName: "İmparator", englishName: "The Emperor",
              uprightMeaning: "Otorite, düzen, istikrar ve güçlü liderlik.",
              reversedMeaning: "Katılık, kontrolcülük ve esneksizlik.",
              symbol: "building.columns"),
        .init(id: 5, turkishName: "Aziz", englishName: "The Hierophant",
              uprightMeaning: "Gelenek, inanç, rehberlik ve evlilik enerjisi.",
              reversedMeaning: "Kuralları sorgulama, özgürlük arayışı, isyan.",
              symbol: "book.closed"),
        .init(id: 6, turkishName: "Aşıklar", englishName: "The Lovers",
              uprightMeaning: "Aşk, uyum, birlik ve önemli bir seçim.",
              reversedMeaning: "Uyumsuzluk, yanlış seçim, duygusal dengesizlik.",
              symbol: "heart"),
        .init(id: 7, turkishName: "Savaş Arabası", englishName: "The Chariot",
              uprightMeaning: "Zafer, irade, kararlılık ve ilerleme.",
              reversedMeaning: "Yön kaybı, kontrolsüzlük ve engeller.",
              symbol: "shield"),
        .init(id: 8, turkishName: "Güç", englishName: "Strength",
              uprightMeaning: "İç güç, cesaret, sabır ve şefkatli kontrol.",
              reversedMeaning: "Özgüven eksikliği, bastırılmış öfke, içsel zayıflık.",
              symbol: "flame"),
        .init(id: 9, turkishName: "Ermiş", englishName: "The Hermit",
              uprightMeaning: "İçe dönüş, bilgelik, arayış ve rehberlik.",
              reversedMeaning: "Aşırı yalnızlaşma, içe kapanma, kaybolmuşluk.",
              symbol: "lantern"),
        .init(id: 10, turkishName: "Kader Çarkı", englishName: "Wheel of Fortune",
              uprightMeaning: "Şans, dönüm noktası, kader ve olumlu değişim.",
              reversedMeaning: "Kontrol dışı olaylar, gecikme, ters giden talih.",
              symbol: "circle.hexagongrid"),
        .init(id: 11, turkishName: "Adalet", englishName: "Justice",
              uprightMeaning: "Adalet, denge, gerçek ve sorumlu kararlar.",
              reversedMeaning: "Adaletsizlik, dürüst olmama, sorumluluktan kaçış.",
              symbol: "scalemass"),
        .init(id: 12, turkishName: "Asılan Adam", englishName: "The Hanged Man",
              uprightMeaning: "Teslimiyet, farklı bir bakış açısı ve anlamlı bekleyiş.",
              reversedMeaning: "Direnç, boş bekleyiş, kurban rolü.",
              symbol: "figure.fall"),
        .init(id: 13, turkishName: "Ölüm", englishName: "Death",
              uprightMeaning: "Dönüşüm, bir sonun ardından gelen yeni başlangıç.",
              reversedMeaning: "Değişime direniş, geçmişe takılı kalma.",
              symbol: "hourglass"),
        .init(id: 14, turkishName: "Denge", englishName: "Temperance",
              uprightMeaning: "Denge, uyum, sabır ve iyileşme.",
              reversedMeaning: "Aşırılık, dengesizlik, sabırsızlık.",
              symbol: "drop.triangle"),
        .init(id: 15, turkishName: "Şeytan", englishName: "The Devil",
              uprightMeaning: "Bağ, tutku, takıntı ve maddi bağlar — farkına var.",
              reversedMeaning: "Zincirlerden kurtulma, özgürleşme ve farkındalık.",
              symbol: "bolt.trianglebadge.exclamationmark"),
        .init(id: 16, turkishName: "Yıkılan Kule", englishName: "The Tower",
              uprightMeaning: "Ani değişim, sarsıntı ve gerçeğin açığa çıkması.",
              reversedMeaning: "Ertelenen yıkım, kademeli ve daha yumuşak değişim.",
              symbol: "tower"),
        .init(id: 17, turkishName: "Yıldız", englishName: "The Star",
              uprightMeaning: "Umut, ilham, şifa ve yenilenme — içine güven dolsun.",
              reversedMeaning: "Geçici umutsuzluk, inancı yeniden bulma çağrısı.",
              symbol: "star"),
        .init(id: 18, turkishName: "Ay", englishName: "The Moon",
              uprightMeaning: "Sezgi, rüyalar ve henüz netleşmemiş duygular.",
              reversedMeaning: "Sislerin dağılması, korkuların yatışması, netlik.",
              symbol: "moon"),
        .init(id: 19, turkishName: "Güneş", englishName: "The Sun",
              uprightMeaning: "Mutluluk, başarı, canlılık ve aydınlık bir dönem.",
              reversedMeaning: "Ertelenen sevinç, geçici bir karamsarlık.",
              symbol: "sun.max"),
        .init(id: 20, turkishName: "Mahkeme", englishName: "Judgement",
              uprightMeaning: "Uyanış, affediş, yenilenme ve önemli bir çağrı.",
              reversedMeaning: "Geçmişe takılma, sert öz eleştiri.",
              symbol: "bell"),
        .init(id: 21, turkishName: "Dünya", englishName: "The World",
              uprightMeaning: "Tamamlanma, başarı, bütünlük ve hak edilmiş ödül.",
              reversedMeaning: "Yarım kalmışlık, kapanmayan bir döngü.",
              symbol: "globe.europe.africa")
    ]

    /// Draw `count` distinct cards, each with a random reversed state, mapped to spread positions.
    static func draw(spread: TarotSpread) -> [DrawnCard] {
        let shuffled = majorArcana.shuffled().prefix(spread.cardCount)
        return zip(shuffled, spread.positions).map { card, position in
            DrawnCard(card: card, isReversed: Bool.random(), positionLabel: position)
        }
    }
}
