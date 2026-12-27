import SwiftUI
import SwiftData

/// "Fallarım" — ana panel sekmesi.
struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(CreditsManager.self) private var credits
    @Environment(Store.self) private var store
    @Environment(StreakManager.self) private var streak
    @Environment(AppRouter.self) private var router

    @Query private var profiles: [UserProfile]
    @Query(sort: \Reading.createdAt, order: .reverse) private var readings: [Reading]

    @State private var showPaywall = false
    @State private var searchText = ""
    @State private var favoritesOnly = false
    @State private var pendingDelete: Reading?

    private var profile: UserProfile? { profiles.first }

    private var filteredReadings: [Reading] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return readings.filter { reading in
            if favoritesOnly && !reading.isFavorite { return false }
            guard !q.isEmpty else { return true }
            return reading.titleText.lowercased().contains(q)
                || reading.interpretation.lowercased().contains(q)
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5..<12: return "Günaydın"
        case 12..<18: return "İyi günler"
        case 18..<22: return "İyi akşamlar"
        default: return "İyi geceler"
        }
    }

    private let columns = [
        GridItem(.flexible(), spacing: Theme.Metrics.spacing),
        GridItem(.flexible(), spacing: Theme.Metrics.spacing)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Metrics.spacing * 1.5) {
                header
                streakBanner
                freeReadingChip
                creditsCard
                quickAccessGrid
                historySection
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.vertical, Theme.Metrics.spacing)
        }
        .scrollContentBackground(.hidden)
        .falnameBackground()
        .navigationTitle("Fallarım")
        .searchable(text: $searchText, prompt: "Fallarında ara")
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .confirmationDialog(
            "Bu falı silmek istediğine emin misin?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Sil", role: .destructive) {
                if let reading = pendingDelete { delete(reading) }
                pendingDelete = nil
            }
            Button("Vazgeç", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("Bu işlem geri alınamaz.")
        }
    }

    // MARK: - Başlık

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(greeting)
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.textSecondary)

            HStack(alignment: .center, spacing: 10) {
                Text(profile?.name.isEmpty == false ? profile!.name : "Hoş geldin")
                    .font(Theme.Typeface.serifLargeTitle())
                    .foregroundStyle(Theme.Colors.textPrimary)

                if let zodiac = profile?.zodiac {
                    HStack(spacing: 5) {
                        Image(systemName: zodiac.symbolName)
                        Text(zodiac.turkishName)
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(Theme.Colors.accent)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 10)
                    .background(Theme.Colors.surface, in: Capsule())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Seri (streak) bandı

    @ViewBuilder
    private var streakBanner: some View {
        if streak.current > 0 {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                        .font(.subheadline)
                        .foregroundStyle(Theme.accentGradient)
                    Text("\(streak.current) gündür Falname'desin")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer(minLength: 0)
                    if streak.best > streak.current {
                        Text("Rekor: \(streak.best)")
                            .font(.caption2)
                            .foregroundStyle(Theme.Colors.textTertiary)
                    }
                }

                if streak.activeToday == false && credits.freeReadingAvailable {
                    Text("Bugünün ücretsiz falını al, serini koru!")
                        .font(.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Colors.surface, in: Capsule(style: .continuous))
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Theme.Colors.accent.opacity(0.35), lineWidth: 1)
            )
        }
    }

    // MARK: - Ücretsiz fal çipi

    @ViewBuilder
    private var freeReadingChip: some View {
        if credits.freeReadingAvailable {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.caption)
                Text("Bugün 1 ücretsiz falın var ✨")
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(Theme.Colors.accent)
            .padding(.vertical, 7)
            .padding(.horizontal, 12)
            .background(Theme.Colors.accent.opacity(0.12), in: Capsule())
            .overlay(
                Capsule().strokeBorder(Theme.Colors.accent.opacity(0.4), lineWidth: 1)
            )
        }
    }

    // MARK: - Jeton kartı

    private var creditsCard: some View {
        HStack(spacing: Theme.Metrics.spacing) {
            VStack(alignment: .leading, spacing: 6) {
                TokenBadge(count: credits.credits)
                if credits.freeReadingAvailable {
                    Label("Bugünkü ücretsiz falın hazır", systemImage: "sun.max.fill")
                        .font(.caption)
                        .foregroundStyle(Theme.Colors.positive)
                } else {
                    Label("Bugünkü ücretsiz fal kullanıldı", systemImage: "moon.zzz.fill")
                        .font(.caption)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
            }
            Spacer()
            GhostButton(title: "Jeton Al", systemImage: "plus.circle") {
                Haptics.shared.light()
                showPaywall = true
            }
        }
        .glassCard(padding: Theme.Metrics.cardPadding)
    }

    // MARK: - Hızlı erişim

    private var quickAccessGrid: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
            SectionHeader(title: "Fal Türleri", icon: "square.grid.2x2.fill")
            LazyVGrid(columns: columns, spacing: Theme.Metrics.spacing) {
                ForEach(ReadingType.allCases) { type in
                    QuickAccessCard(type: type) {
                        Haptics.shared.light()
                        router.selection = tab(for: type)
                    }
                }
            }
        }
    }

    // MARK: - Geçmiş

    private var historySection: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
            HStack {
                SectionHeader(title: "Geçmiş Fallarım", icon: "clock.arrow.circlepath")
                Spacer()
                if !readings.isEmpty {
                    Button {
                        Haptics.shared.light()
                        favoritesOnly.toggle()
                    } label: {
                        Image(systemName: favoritesOnly ? "heart.fill" : "heart")
                            .font(.subheadline)
                            .foregroundStyle(Theme.Colors.accent)
                            .padding(8)
                            .background(Theme.Colors.surface, in: Circle())
                    }
                    .accessibilityLabel(favoritesOnly ? "Tüm fallar" : "Sadece favoriler")
                }
            }

            if readings.isEmpty {
                EmptyStateView(
                    icon: "sparkles",
                    title: "Henüz fal yok",
                    message: "İlk falına baktığında burada görünecek. Bir fal türü seç ve başla."
                )
            } else if filteredReadings.isEmpty {
                EmptyStateView(
                    icon: "magnifyingglass",
                    title: "Sonuç yok",
                    message: favoritesOnly ? "Henüz favori falın yok." : "Aramana uyan bir fal bulunamadı."
                )
            } else {
                VStack(spacing: 10) {
                    ForEach(filteredReadings) { reading in
                        NavigationLink {
                            HistoryDetailView(reading: reading)
                        } label: {
                            HistoryRow(reading: reading)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                pendingDelete = reading
                            } label: {
                                Label("Sil", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
    }

    private func tab(for type: ReadingType) -> AppTab {
        switch type {
        case .coffee: .coffee
        case .dream: .dream
        case .horoscope: .horoscope
        case .tarot: .tarot
        }
    }

    private func delete(_ reading: Reading) {
        Haptics.shared.medium()
        context.delete(reading)
        try? context.save()
    }
}

// MARK: - Hızlı erişim kartı

private struct QuickAccessCard: View {
    let type: ReadingType
    let action: () -> Void
    @State private var pressed = false

    var body: some View {
        Button {
            action()
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: type.icon)
                    .font(.title)
                    .foregroundStyle(Theme.Colors.accent)
                Spacer(minLength: 8)
                Text(type.title)
                    .font(Theme.Typeface.serifHeadline())
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(type.subtitle)
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .leading)
            .glassCard(padding: Theme.Metrics.cardPadding)
            .scaleEffect(pressed ? 0.96 : 1)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in withAnimation(.easeOut(duration: 0.15)) { pressed = true } }
                .onEnded { _ in withAnimation(.easeOut(duration: 0.2)) { pressed = false } }
        )
    }
}

// MARK: - Geçmiş satırı

private struct HistoryRow: View {
    let reading: Reading

    var body: some View {
        HStack(spacing: Theme.Metrics.spacing) {
            Image(systemName: reading.type.icon)
                .font(.title3)
                .foregroundStyle(Theme.Colors.accent)
                .frame(width: 40, height: 40)
                .background(Theme.Colors.surfaceRaised, in: RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(reading.titleText)
                    .font(.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Text(reading.createdAt.formatted(.relative(presentation: .named)))
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
            Spacer()
            if reading.isFavorite {
                Image(systemName: "heart.fill")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.accent)
            }
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(Theme.Colors.textTertiary)
        }
        .glassCard(padding: Theme.Metrics.cardPadding)
    }
}

// MARK: - Fal Detay

/// Tek bir falın tüm yorumunu gösteren ekran.
struct HistoryDetailView: View {
    @Bindable var reading: Reading
    @Environment(\.modelContext) private var context

    private var paragraphs: [String] {
        reading.interpretation
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
                // Başlık
                HStack(spacing: 10) {
                    Image(systemName: reading.type.icon)
                        .foregroundStyle(Theme.Colors.accent)
                    Text(reading.type.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.Colors.textSecondary)
                }

                Text(reading.titleText)
                    .font(Theme.Typeface.serifTitle())
                    .foregroundStyle(Theme.Colors.textPrimary)

                Text(reading.createdAt.formatted(date: .long, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)

                // Görsel
                if let data = reading.imageData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                                .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
                        )
                }

                // Giriş metni (varsa)
                if !reading.inputText.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Anlattığın")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .textCase(.uppercase)
                        Text(reading.inputText)
                            .font(.callout)
                            .italic()
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(padding: Theme.Metrics.cardPadding)
                }

                // Yorum — yapılandırılmış JSON varsa zengin, yoksa düz paragraf
                structuredBody

                Text("Yapay zekâ yorumları eğlence amaçlıdır.")
                    .font(.caption2)
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 4)
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .padding(.vertical, Theme.Metrics.spacing)
        }
        .scrollContentBackground(.hidden)
        .falnameBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: shareText) {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundStyle(Theme.Colors.accent)
                }
                .accessibilityLabel("Falı paylaş")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    toggleFavorite()
                } label: {
                    Image(systemName: reading.isFavorite ? "heart.fill" : "heart")
                        .foregroundStyle(Theme.Colors.accent)
                }
                .accessibilityLabel(reading.isFavorite ? "Favorilerden çıkar" : "Favorilere ekle")
            }
        }
    }

    private var shareText: String {
        "\(reading.titleText)\n\n\(reading.interpretation)\n\n— Falname"
    }

    // MARK: - Yapılandırılmış gövde

    @ViewBuilder
    private var structuredBody: some View {
        if let json = reading.structuredJSON,
           let data = json.data(using: .utf8),
           let rich = decodedRichBody(from: data) {
            rich
        } else {
            fallbackBody
        }
    }

    private func decodedRichBody(from data: Data) -> AnyView? {
        let decoder = JSONDecoder()
        switch reading.type {
        case .coffee:
            if let r = try? decoder.decode(HistoryCoffee.self, from: data) {
                return AnyView(HistoryCoffeeBody(result: r))
            }
        case .dream:
            if let r = try? decoder.decode(HistoryDream.self, from: data) {
                return AnyView(HistoryDreamBody(result: r))
            }
        case .horoscope:
            if let r = try? decoder.decode(HistoryHoroscope.self, from: data) {
                return AnyView(HistoryHoroscopeBody(result: r))
            }
        case .tarot:
            if let r = try? decoder.decode(HistoryTarot.self, from: data) {
                return AnyView(HistoryTarotBody(result: r))
            }
        }
        return nil
    }

    private var fallbackBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, para in
                Text(para)
                    .font(.body)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineSpacing(5)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: Theme.Metrics.cardPadding)
    }

    private func toggleFavorite() {
        reading.isFavorite.toggle()
        Haptics.shared.reveal()
        try? context.save()
    }
}

// MARK: - Geçmiş için yerel JSON modelleri (özellik dosyalarındaki tiplerle çakışmaz)

private struct HistorySymbol: Decodable, Hashable {
    let isim: String
    let anlam: String
}

private struct HistoryCoffee: Decodable {
    let genel: String
    let ask: String
    let paraIs: String
    let saglik: String
    let yakinGelecek: String
    let dilek: String?
    let semboller: [HistorySymbol]?
    let sansSkoru: Int?
}

private struct HistoryDream: Decodable {
    let genel: String
    let semboller: [HistorySymbol]?
    let mesaj: String
}

private struct HistoryHoroscope: Decodable {
    let genel: String
    let ask: String?
    let kariyer: String?
    let saglik: String?
    let sansliSayi: Int?
    let sansliRenk: String?
    let soz: String?
}

private struct HistoryCard: Decodable, Hashable {
    let isim: String
    let anlam: String
}

private struct HistoryTarot: Decodable {
    let kartlar: [HistoryCard]?
    let sentez: String
    let tavsiye: String?
}

// MARK: - Bölümlü kart yardımcıları

/// Tek başlık + metin içeren cam kart.
private struct HistorySectionCard: View {
    let title: String
    let icon: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.Colors.accent)
                .textCase(.uppercase)
            Text(text)
                .font(.body)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineSpacing(5)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: Theme.Metrics.cardPadding)
    }
}

/// İsim/anlam çiftlerini listeleyen sembol kartı.
private struct HistorySymbolsCard: View {
    let title: String
    let symbols: [HistorySymbol]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: "sparkle")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.Colors.accent)
                .textCase(.uppercase)
            ForEach(symbols, id: \.self) { s in
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.isim)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text(s.anlam)
                        .font(.callout)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: Theme.Metrics.cardPadding)
    }
}

private struct HistoryCoffeeBody: View {
    let result: HistoryCoffee
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
            HistorySectionCard(title: "Genel", icon: "sparkles", text: result.genel)
            HistorySectionCard(title: "Aşk", icon: "heart.fill", text: result.ask)
            HistorySectionCard(title: "Para & İş", icon: "briefcase.fill", text: result.paraIs)
            HistorySectionCard(title: "Sağlık", icon: "leaf.fill", text: result.saglik)
            HistorySectionCard(title: "Yakın Gelecek", icon: "clock.fill", text: result.yakinGelecek)
            if let dilek = result.dilek, !dilek.isEmpty {
                HistorySectionCard(title: "Dileğin", icon: "star.fill", text: dilek)
            }
            if let symbols = result.semboller, !symbols.isEmpty {
                HistorySymbolsCard(title: "Semboller", symbols: symbols)
            }
        }
    }
}

private struct HistoryDreamBody: View {
    let result: HistoryDream
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
            HistorySectionCard(title: "Anlam", icon: "moon.stars.fill", text: result.genel)
            if let symbols = result.semboller, !symbols.isEmpty {
                HistorySymbolsCard(title: "Semboller", symbols: symbols)
            }
            HistorySectionCard(title: "Mesaj", icon: "envelope.fill", text: result.mesaj)
        }
    }
}

private struct HistoryHoroscopeBody: View {
    let result: HistoryHoroscope
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
            HistorySectionCard(title: "Genel", icon: "sparkles", text: result.genel)
            if let ask = result.ask, !ask.isEmpty {
                HistorySectionCard(title: "Aşk", icon: "heart.fill", text: ask)
            }
            if let kariyer = result.kariyer, !kariyer.isEmpty {
                HistorySectionCard(title: "Kariyer", icon: "briefcase.fill", text: kariyer)
            }
            if let saglik = result.saglik, !saglik.isEmpty {
                HistorySectionCard(title: "Sağlık", icon: "leaf.fill", text: saglik)
            }
            if result.sansliSayi != nil || (result.sansliRenk?.isEmpty == false) || (result.soz?.isEmpty == false) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Şanslı", systemImage: "clover.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.Colors.accent)
                        .textCase(.uppercase)
                    if let sayi = result.sansliSayi {
                        Text("Şanslı sayı: \(sayi)")
                            .font(.callout)
                            .foregroundStyle(Theme.Colors.textPrimary)
                    }
                    if let renk = result.sansliRenk, !renk.isEmpty {
                        Text("Şanslı renk: \(renk)")
                            .font(.callout)
                            .foregroundStyle(Theme.Colors.textPrimary)
                    }
                    if let soz = result.soz, !soz.isEmpty {
                        Text("“\(soz)”")
                            .font(.callout)
                            .italic()
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(padding: Theme.Metrics.cardPadding)
            }
        }
    }
}

private struct HistoryTarotBody: View {
    let result: HistoryTarot
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
            if let kartlar = result.kartlar, !kartlar.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Kartlar", systemImage: "rectangle.portrait.on.rectangle.portrait.angled.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.Colors.accent)
                        .textCase(.uppercase)
                    ForEach(kartlar, id: \.self) { kart in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(kart.isim)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Text(kart.anlam)
                                .font(.callout)
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(padding: Theme.Metrics.cardPadding)
            }
            HistorySectionCard(title: "Sentez", icon: "sparkles", text: result.sentez)
            if let tavsiye = result.tavsiye, !tavsiye.isEmpty {
                HistorySectionCard(title: "Tavsiye", icon: "lightbulb.fill", text: tavsiye)
            }
        }
    }
}
