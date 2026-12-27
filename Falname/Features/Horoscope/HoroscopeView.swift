import SwiftUI
import SwiftData

// MARK: - Local Result Models

struct HoroscopeResult: Decodable {
    let genel: String
    let ask: String?
    let kariyer: String?
    let saglik: String?
    let sansliSayi: Int?
    let sansliRenk: String?
    let soz: String?
}

struct CompatibilityResult: Decodable {
    let uyumYuzdesi: Int
    let genel: String
    let ask: String?
    let iletisim: String?
    let tavsiye: String?
}

// MARK: - Horoscope Mode

enum HoroscopeMode: String, CaseIterable, Identifiable {
    case daily = "Günlük"
    case compatibility = "Uyum"
    case chart = "Harita"
    var id: String { rawValue }
}

// MARK: - View Model

@Observable
@MainActor
final class HoroscopeViewModel {
    var dailyState: LoadState<HoroscopeResult> = .idle
    var compatibilityState: LoadState<CompatibilityResult> = .idle
    var chartState: LoadState<String> = .idle

    // MARK: Daily

    /// Generates a daily reading. Returns `true` on success so the caller can
    /// register streak / refund. Does NOT persist — saving is an explicit user
    /// action (see `saveDaily`) to keep the history clean of re-rolls.
    @discardableResult
    func fetchDaily(sign: ZodiacSign, period: String, periodLabel: String, name: String, personaClause: String, context: ModelContext) async -> Bool {
        dailyState = .loading
        let schema = JSONSchema.object(
            properties: [
                "genel": .string(),
                "ask": .string(),
                "kariyer": .string(),
                "saglik": .string(),
                "sansliSayi": .integer(min: 1, max: 99),
                "sansliRenk": .string(),
                "soz": .string()
            ],
            required: ["genel", "ask", "kariyer", "saglik"]
        )
        do {
            let raw = try await GeminiService.shared.generateJSON(
                system: Prompts.horoscopeSystem(),
                user: Prompts.horoscopeUser(sign: sign, period: period, name: name) + personaClause,
                schema: schema,
                temperature: 0.8
            )
            let result: HoroscopeResult
            if let data = raw.data(using: .utf8),
               let decoded = try? JSONDecoder().decode(HoroscopeResult.self, from: data) {
                result = decoded
            } else {
                result = HoroscopeResult(
                    genel: raw, ask: nil, kariyer: nil, saglik: nil,
                    sansliSayi: nil, sansliRenk: nil, soz: nil
                )
            }
            Haptics.shared.reveal()
            dailyState = .success(result)
            return true
        } catch {
            dailyState = .failure((error as? LocalizedError)?.errorDescription ?? "Yıldızlar şu an okunamadı. Lütfen tekrar dene.")
            return false
        }
    }

    /// Explicitly persists the current daily result to history.
    func saveDaily(sign: ZodiacSign, periodLabel: String, result: HoroscopeResult, context: ModelContext) {
        var combinedParts: [String] = ["Genel: \(result.genel)"]
        if let a = result.ask { combinedParts.append("Aşk: \(a)") }
        if let k = result.kariyer { combinedParts.append("Kariyer: \(k)") }
        if let s = result.saglik { combinedParts.append("Sağlık: \(s)") }
        let combined = combinedParts.joined(separator: "\n\n")

        let reading = Reading(
            type: .horoscope,
            titleText: "\(sign.turkishName) · \(periodLabel)",
            interpretation: combined
        )
        context.insert(reading)
        try? context.save()
    }

    // MARK: Compatibility

    @discardableResult
    func fetchCompatibility(a: ZodiacSign, b: ZodiacSign, personaClause: String, context: ModelContext) async -> Bool {
        compatibilityState = .loading
        let schema = JSONSchema.object(
            properties: [
                "uyumYuzdesi": .integer(min: 0, max: 100),
                "genel": .string(),
                "ask": .string(),
                "iletisim": .string(),
                "tavsiye": .string()
            ],
            required: ["uyumYuzdesi", "genel"]
        )
        do {
            let raw = try await GeminiService.shared.generateJSON(
                system: Prompts.horoscopeSystem(),
                user: Prompts.compatibilityUser(a: a, b: b) + personaClause,
                schema: schema,
                temperature: 0.8
            )
            guard let data = raw.data(using: .utf8),
                  let result = try? JSONDecoder().decode(CompatibilityResult.self, from: data) else {
                compatibilityState = .failure("Sonuç çözümlenemedi. Lütfen tekrar dene.")
                return false
            }
            Haptics.shared.reveal()
            compatibilityState = .success(result)
            return true
        } catch {
            compatibilityState = .failure((error as? LocalizedError)?.errorDescription ?? "Uyum hesaplanamadı. Lütfen tekrar dene.")
            return false
        }
    }

    /// Explicitly persists the current compatibility result to history.
    func saveCompatibility(a: ZodiacSign, b: ZodiacSign, result: CompatibilityResult, context: ModelContext) {
        var combinedParts: [String] = ["Uyum: %\(result.uyumYuzdesi)", "Genel: \(result.genel)"]
        if let v = result.ask { combinedParts.append("Aşk: \(v)") }
        if let v = result.iletisim { combinedParts.append("İletişim: \(v)") }
        if let v = result.tavsiye { combinedParts.append("Tavsiye: \(v)") }
        let combined = combinedParts.joined(separator: "\n\n")

        let reading = Reading(
            type: .horoscope,
            titleText: "\(a.turkishName) ♥ \(b.turkishName) Uyumu",
            interpretation: combined
        )
        context.insert(reading)
        try? context.save()
    }

    // MARK: Birth Chart

    @discardableResult
    func fetchChart(sun: ZodiacSign, name: String, hasTime: Bool, personaClause: String, context: ModelContext) async -> Bool {
        chartState = .loading
        do {
            let text = try await GeminiService.shared.generateText(
                system: Prompts.horoscopeSystem(),
                user: Prompts.birthChartUser(sun: sun, name: name, hasTime: hasTime) + personaClause,
                temperature: 0.8
            )
            Haptics.shared.reveal()
            chartState = .success(text)
            return true
        } catch {
            chartState = .failure((error as? LocalizedError)?.errorDescription ?? "Harita yorumlanamadı. Lütfen tekrar dene.")
            return false
        }
    }

    /// Explicitly persists the current birth chart result to history.
    func saveChart(text: String, context: ModelContext) {
        let reading = Reading(
            type: .horoscope,
            titleText: "Doğum Haritası",
            interpretation: text
        )
        context.insert(reading)
        try? context.save()
    }
}

// MARK: - Main View

struct HoroscopeView: View {
    @Environment(CreditsManager.self) private var credits
    @Environment(StreakManager.self) private var streak
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]
    @Query(sort: \Reading.createdAt, order: .reverse) private var allReadings: [Reading]

    @State private var viewModel = HoroscopeViewModel()
    @State private var mode: HoroscopeMode = .daily
    @State private var showPaywall = false

    private var profile: UserProfile? { profiles.first }
    private var userName: String { profile?.name ?? "" }
    private var userSign: ZodiacSign { profile?.zodiac ?? .aries }

    /// Personalization clause appended to every horoscope prompt.
    private var personaClause: String {
        Prompts.personaContext(
            PersonContext.build(
                profile: profile,
                recent: Array(allReadings.prefix(5)),
                excluding: .horoscope
            )
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Metrics.spacing) {
                    Picker("Mod", selection: $mode) {
                        ForEach(HoroscopeMode.allCases) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, Theme.Metrics.screenPadding)
                    .padding(.top, Theme.Metrics.spacing)

                    switch mode {
                    case .daily:
                        DailyHoroscopeSection(
                            viewModel: viewModel,
                            defaultSign: userSign,
                            userName: userName,
                            personaClause: personaClause,
                            requestRead: requestRead
                        )
                    case .compatibility:
                        CompatibilitySection(
                            viewModel: viewModel,
                            defaultSign: userSign,
                            personaClause: personaClause,
                            requestRead: requestRead
                        )
                    case .chart:
                        BirthChartSection(
                            viewModel: viewModel,
                            profile: profile,
                            userName: userName,
                            personaClause: personaClause,
                            requestRead: requestRead
                        )
                    }
                }
                .padding(.bottom, Theme.Metrics.spacing * 2)
            }
            .falnameBackground()
            .navigationTitle("Burç & Astroloji")
            .sheet(isPresented: $showPaywall) {
                PaywallView()
            }
        }
    }

    /// Gate a generation action on credits. Consumes a charge up front, then on
    /// success registers streak activity and on failure refunds the charge.
    /// `work` performs the async fetch and returns `true` on success.
    private func requestRead(_ work: @escaping () async -> Bool) {
        guard credits.canRead else {
            showPaywall = true
            Haptics.shared.light()
            return
        }
        guard let charge = credits.consumeReading() else {
            showPaywall = true
            return
        }
        Haptics.shared.medium()
        Task {
            let ok = await work()
            if ok {
                streak.registerActivity()
            } else {
                credits.refund(charge)
            }
        }
    }
}

// MARK: - Daily Section

private struct DailyHoroscopeSection: View {
    let viewModel: HoroscopeViewModel
    let defaultSign: ZodiacSign
    let userName: String
    let personaClause: String
    let requestRead: (@escaping () async -> Bool) -> Void
    @Environment(\.modelContext) private var context

    @State private var selectedSign: ZodiacSign = .aries
    @State private var period: DailyPeriod = .today
    @State private var didInit = false

    enum DailyPeriod: String, CaseIterable, Identifiable {
        case today = "Bugün"
        case week = "Bu Hafta"
        case month = "Bu Ay"
        var id: String { rawValue }
        var apiValue: String {
            switch self {
            case .today: return "günlük"
            case .week: return "haftalık"
            case .month: return "aylık"
            }
        }
    }

    var body: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            ZodiacSelectorStrip(selectedSign: $selectedSign)

            Picker("Dönem", selection: $period) {
                ForEach(DailyPeriod.allCases) { p in
                    Text(p.rawValue).tag(p)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, Theme.Metrics.screenPadding)

            PrimaryButton(
                title: "Yorumu Getir",
                systemImage: "sparkles",
                isLoading: viewModel.dailyState.isLoading
            ) {
                requestRead {
                    await viewModel.fetchDaily(
                        sign: selectedSign,
                        period: period.apiValue,
                        periodLabel: period.rawValue,
                        name: userName,
                        personaClause: personaClause,
                        context: context
                    )
                }
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)

            content
                .padding(.horizontal, Theme.Metrics.screenPadding)
        }
        .onAppear {
            if !didInit {
                selectedSign = defaultSign
                didInit = true
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.dailyState {
        case .idle:
            EmptyStateView(
                icon: "moon.stars",
                title: "Yıldızlar Hazır",
                message: "Burcunu ve dönemi seç, yorumunu getirelim."
            )
        case .loading:
            VStack(spacing: Theme.Metrics.spacing) {
                Text("Yıldızlar okunuyor...")
                    .font(Theme.Typeface.serifHeadline())
                    .foregroundStyle(Theme.Colors.textSecondary)
                ReadingSkeleton()
            }
        case .failure(let message):
            ErrorRetryView(message: message) {
                requestRead {
                    await viewModel.fetchDaily(
                        sign: selectedSign,
                        period: period.apiValue,
                        periodLabel: period.rawValue,
                        name: userName,
                        personaClause: personaClause,
                        context: context
                    )
                }
            }
        case .success(let result):
            DailyResultView(sign: selectedSign, result: result) {
                viewModel.saveDaily(
                    sign: selectedSign,
                    periodLabel: period.rawValue,
                    result: result,
                    context: context
                )
            }
        }
    }
}

// MARK: - Zodiac Selector Strip

private struct ZodiacSelectorStrip: View {
    @Binding var selectedSign: ZodiacSign

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(ZodiacSign.allCases) { sign in
                    let isSelected = sign == selectedSign
                    Button {
                        Haptics.shared.light()
                        selectedSign = sign
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: sign.symbolName)
                                .font(.system(size: 22, weight: .medium))
                            Text(sign.turkishName)
                                .font(.caption2)
                                .lineLimit(1)
                        }
                        .frame(width: 70, height: 70)
                        .foregroundStyle(isSelected ? Theme.Colors.base : Theme.Colors.textSecondary)
                        .background {
                            RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous)
                                .fill(isSelected ? AnyShapeStyle(Theme.accentGradient) : AnyShapeStyle(Theme.Colors.surface))
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous)
                                .strokeBorder(Theme.Colors.hairline, lineWidth: isSelected ? 0 : 1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
        }
    }
}

// MARK: - Daily Result

private struct DailyResultView: View {
    let sign: ZodiacSign
    let result: HoroscopeResult
    let onSave: () -> Void

    var body: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            // Header
            VStack(spacing: 8) {
                Image(systemName: sign.symbolName)
                    .font(.system(size: 56, weight: .light))
                    .foregroundStyle(Theme.accentGradient)
                Text(sign.turkishName)
                    .font(Theme.Typeface.serifTitle())
                    .foregroundStyle(Theme.Colors.textPrimary)
                HStack(spacing: 8) {
                    Label(sign.element.rawValue, systemImage: "flame")
                    Text("·")
                    Text(sign.rulingPlanet)
                }
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.textTertiary)
            }
            .frame(maxWidth: .infinity)
            .glassCard(padding: Theme.Metrics.cardPadding)

            // Genel rendered progressively for a "revealing" feel.
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Genel", icon: "sparkles")
                TypewriterText(
                    text: result.genel,
                    font: .body,
                    color: Theme.Colors.textSecondary
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .glassCard(padding: Theme.Metrics.cardPadding)
            if let ask = result.ask {
                interpretationCard(title: "Aşk", icon: "heart", text: ask)
            }
            if let kariyer = result.kariyer {
                interpretationCard(title: "Kariyer", icon: "briefcase", text: kariyer)
            }
            if let saglik = result.saglik {
                interpretationCard(title: "Sağlık", icon: "leaf", text: saglik)
            }

            if result.sansliSayi != nil || result.sansliRenk != nil {
                HStack(spacing: 12) {
                    if let sayi = result.sansliSayi {
                        luckyBadge(icon: "number", label: "Şanslı Sayı", value: "\(sayi)")
                    }
                    if let renk = result.sansliRenk {
                        luckyBadge(icon: "paintpalette", label: "Şanslı Renk", value: renk)
                    }
                }
            }

            if let soz = result.soz, !soz.isEmpty {
                QuoteView(text: soz)
            }

            SaveToHistoryButton(action: onSave)
        }
    }

    private func interpretationCard(title: String, icon: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: title, icon: icon)
            Text(text)
                .font(.body)
                .foregroundStyle(Theme.Colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .glassCard(padding: Theme.Metrics.cardPadding)
    }

    private func luckyBadge(icon: String, label: String, value: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Theme.Colors.accent)
            Text(value)
                .font(Theme.Typeface.serifHeadline())
                .foregroundStyle(Theme.Colors.textPrimary)
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.Colors.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .glassCard(padding: 14)
    }
}

// MARK: - Save To History Button

/// Explicit "add to history" action. A reading is only persisted when the user
/// taps this, keeping "Geçmiş Fallarım" free of re-roll noise. Shows a brief
/// "Kaydedildi ✓" confirmation and disables itself once tapped.
private struct SaveToHistoryButton: View {
    let action: () -> Void

    @State private var saved = false

    var body: some View {
        Button {
            guard !saved else { return }
            Haptics.shared.light()
            action()
            withAnimation(.smooth) { saved = true }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: saved ? "checkmark.circle.fill" : "bookmark")
                Text(saved ? "Kaydedildi" : "Geçmişe Ekle")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(saved ? Theme.Colors.accent : Theme.Colors.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background {
                RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous)
                    .fill(Theme.Colors.surface)
            }
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous)
                    .strokeBorder(saved ? Theme.Colors.accent.opacity(0.5) : Theme.Colors.hairline, lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .disabled(saved)
    }
}

// MARK: - Quote

private struct QuoteView: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "quote.opening")
                .font(.title2)
                .foregroundStyle(Theme.Colors.accent)
            Text(text)
                .font(Theme.Typeface.serifHeadline())
                .italic()
                .foregroundStyle(Theme.Colors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .glassCard(padding: Theme.Metrics.cardPadding)
    }
}

// MARK: - Compatibility Section

private struct CompatibilitySection: View {
    let viewModel: HoroscopeViewModel
    let defaultSign: ZodiacSign
    let personaClause: String
    let requestRead: (@escaping () async -> Bool) -> Void
    @Environment(\.modelContext) private var context

    @State private var signA: ZodiacSign = .aries
    @State private var signB: ZodiacSign = .leo
    @State private var didInit = false

    var body: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            HStack(spacing: 12) {
                signMenu(title: "Senin Burcun", selection: $signA)
                Image(systemName: "heart.fill")
                    .foregroundStyle(Theme.Colors.accent)
                    .font(.title3)
                signMenu(title: "Partnerin Burcu", selection: $signB)
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)

            PrimaryButton(
                title: "Uyumu Hesapla",
                systemImage: "heart.text.square",
                isLoading: viewModel.compatibilityState.isLoading
            ) {
                requestRead {
                    await viewModel.fetchCompatibility(a: signA, b: signB, personaClause: personaClause, context: context)
                }
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)

            content
                .padding(.horizontal, Theme.Metrics.screenPadding)
        }
        .onAppear {
            if !didInit {
                signA = defaultSign
                signB = ZodiacSign.allCases.first(where: { $0 != defaultSign }) ?? .leo
                didInit = true
            }
        }
    }

    private func signMenu(title: String, selection: Binding<ZodiacSign>) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Theme.Colors.textTertiary)
            Menu {
                ForEach(ZodiacSign.allCases) { sign in
                    Button {
                        Haptics.shared.light()
                        selection.wrappedValue = sign
                    } label: {
                        Label(sign.turkishName, systemImage: sign.symbolName)
                    }
                }
            } label: {
                VStack(spacing: 6) {
                    Image(systemName: selection.wrappedValue.symbolName)
                        .font(.title2)
                        .foregroundStyle(Theme.Colors.accent)
                    Text(selection.wrappedValue.turkishName)
                        .font(.subheadline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background {
                    RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous)
                        .fill(Theme.Colors.surface)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous)
                        .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.compatibilityState {
        case .idle:
            EmptyStateView(
                icon: "heart.circle",
                title: "İki Kalp, Bir Yorum",
                message: "İki burç seç ve aralarındaki uyumu keşfet."
            )
        case .loading:
            VStack(spacing: Theme.Metrics.spacing) {
                Text("Yıldızlar okunuyor...")
                    .font(Theme.Typeface.serifHeadline())
                    .foregroundStyle(Theme.Colors.textSecondary)
                ReadingSkeleton()
            }
        case .failure(let message):
            ErrorRetryView(message: message) {
                requestRead {
                    await viewModel.fetchCompatibility(a: signA, b: signB, personaClause: personaClause, context: context)
                }
            }
        case .success(let result):
            CompatibilityResultView(a: signA, b: signB, result: result) {
                viewModel.saveCompatibility(a: signA, b: signB, result: result, context: context)
            }
        }
    }
}

// MARK: - Compatibility Result

private struct CompatibilityResultView: View {
    let a: ZodiacSign
    let b: ZodiacSign
    let result: CompatibilityResult
    let onSave: () -> Void

    @State private var animatedProgress: CGFloat = 0

    var body: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            VStack(spacing: 20) {
                HStack(spacing: 24) {
                    signGlyph(a)
                    Image(systemName: "heart.fill")
                        .font(.title)
                        .foregroundStyle(Theme.Colors.accent)
                    signGlyph(b)
                }

                ZStack {
                    Circle()
                        .stroke(Theme.Colors.hairline, lineWidth: 14)
                    Circle()
                        .trim(from: 0, to: animatedProgress)
                        .stroke(
                            Theme.accentGradient,
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 2) {
                        Text("%\(result.uyumYuzdesi)")
                            .font(Theme.Typeface.serifLargeTitle())
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Text("Uyum")
                            .font(.caption)
                            .foregroundStyle(Theme.Colors.textTertiary)
                    }
                }
                .frame(width: 180, height: 180)
            }
            .frame(maxWidth: .infinity)
            .glassCard(padding: Theme.Metrics.cardPadding)

            interpretationCard(title: "Genel", icon: "sparkles", text: result.genel)
            if let ask = result.ask {
                interpretationCard(title: "Aşk", icon: "heart", text: ask)
            }
            if let iletisim = result.iletisim {
                interpretationCard(title: "İletişim", icon: "bubble.left.and.bubble.right", text: iletisim)
            }
            if let tavsiye = result.tavsiye {
                interpretationCard(title: "Tavsiye", icon: "lightbulb", text: tavsiye)
            }

            SaveToHistoryButton(action: onSave)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.1)) {
                animatedProgress = CGFloat(result.uyumYuzdesi) / 100.0
            }
        }
    }

    private func signGlyph(_ sign: ZodiacSign) -> some View {
        VStack(spacing: 6) {
            Image(systemName: sign.symbolName)
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(Theme.accentGradient)
            Text(sign.turkishName)
                .font(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
    }

    private func interpretationCard(title: String, icon: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: title, icon: icon)
            Text(text)
                .font(.body)
                .foregroundStyle(Theme.Colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .glassCard(padding: Theme.Metrics.cardPadding)
    }
}

// MARK: - Birth Chart Section

private struct BirthChartSection: View {
    let viewModel: HoroscopeViewModel
    let profile: UserProfile?
    let userName: String
    let personaClause: String
    let requestRead: (@escaping () async -> Bool) -> Void
    @Environment(\.modelContext) private var context

    private var sunSign: ZodiacSign? { profile?.zodiac }
    private var hasTime: Bool { profile?.birthTime != nil }

    var body: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            if profile?.birthDate == nil || sunSign == nil {
                EmptyStateView(
                    icon: "calendar.badge.exclamationmark",
                    title: "Doğum Bilgisi Gerekli",
                    message: "Doğum haritanı çıkarabilmemiz için Profil sekmesinden doğum tarihini ekle."
                )
                .padding(.horizontal, Theme.Metrics.screenPadding)
            } else if let sun = sunSign {
                VStack(spacing: 12) {
                    Text("Güneş Burcun")
                        .font(.caption)
                        .foregroundStyle(Theme.Colors.textTertiary)
                    HStack(spacing: 10) {
                        Image(systemName: sun.symbolName)
                            .font(.title)
                            .foregroundStyle(Theme.accentGradient)
                        Text(sun.turkishName)
                            .font(Theme.Typeface.serifTitle2())
                            .foregroundStyle(Theme.Colors.textPrimary)
                    }
                }
                .frame(maxWidth: .infinity)
                .glassCard(padding: Theme.Metrics.cardPadding)
                .padding(.horizontal, Theme.Metrics.screenPadding)

                NatalWheelView(highlightedSign: sun)
                    .frame(height: 300)
                    .padding(.horizontal, Theme.Metrics.screenPadding)

                PrimaryButton(
                    title: "Doğum Haritamı Yorumla",
                    systemImage: "globe.europe.africa",
                    isLoading: viewModel.chartState.isLoading
                ) {
                    requestRead {
                        await viewModel.fetchChart(sun: sun, name: userName, hasTime: hasTime, personaClause: personaClause, context: context)
                    }
                }
                .padding(.horizontal, Theme.Metrics.screenPadding)

                content(sun: sun)
                    .padding(.horizontal, Theme.Metrics.screenPadding)
            }
        }
    }

    @ViewBuilder
    private func content(sun: ZodiacSign) -> some View {
        switch viewModel.chartState {
        case .idle:
            EmptyView()
        case .loading:
            VStack(spacing: Theme.Metrics.spacing) {
                Text("Yıldızlar okunuyor...")
                    .font(Theme.Typeface.serifHeadline())
                    .foregroundStyle(Theme.Colors.textSecondary)
                ReadingSkeleton()
            }
        case .failure(let message):
            ErrorRetryView(message: message) {
                requestRead {
                    await viewModel.fetchChart(sun: sun, name: userName, hasTime: hasTime, personaClause: personaClause, context: context)
                }
            }
        case .success(let text):
            VStack(spacing: Theme.Metrics.spacing) {
                let paras = paragraphs(of: text)
                ForEach(Array(paras.enumerated()), id: \.offset) { index, para in
                    // First paragraph reveals progressively; the rest stay static
                    // so long charts don't feel sluggish.
                    Group {
                        if index == 0 {
                            TypewriterText(
                                text: para,
                                font: .body,
                                color: Theme.Colors.textSecondary
                            )
                        } else {
                            Text(para)
                                .font(.body)
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(padding: Theme.Metrics.cardPadding)
                }

                SaveToHistoryButton {
                    viewModel.saveChart(text: text, context: context)
                }
            }
        }
    }

    private func paragraphs(of text: String) -> [String] {
        text
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

// MARK: - Natal Wheel

struct NatalWheelView: View {
    let highlightedSign: ZodiacSign

    private let glyphs = ZodiacSign.allCases

    @State private var appeared = false

    var body: some View {
        wheel
            .rotationEffect(.degrees(appeared ? 0 : -18))
            .opacity(appeared ? 1 : 0)
            .scaleEffect(appeared ? 1 : 0.92)
            .onAppear {
                guard !appeared else { return }
                withAnimation(.spring(response: 1.1, dampingFraction: 0.7)) {
                    appeared = true
                }
            }
    }

    private var wheel: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 24
            let innerRadius = radius * 0.62

            let gold = GraphicsContext.Shading.color(Theme.Colors.accent)
            let faint = GraphicsContext.Shading.color(Theme.Colors.hairline)

            // Outer + inner circles
            var outer = Path()
            outer.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            context.stroke(outer, with: gold, lineWidth: 1.5)

            var inner = Path()
            inner.addEllipse(in: CGRect(x: center.x - innerRadius, y: center.y - innerRadius, width: innerRadius * 2, height: innerRadius * 2))
            context.stroke(inner, with: faint, lineWidth: 1)

            // 12 segment dividers
            for i in 0..<12 {
                let angle = (Double(i) / 12.0) * 2 * .pi - .pi / 2
                let p1 = CGPoint(x: center.x + cos(angle) * innerRadius, y: center.y + sin(angle) * innerRadius)
                let p2 = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
                var line = Path()
                line.move(to: p1)
                line.addLine(to: p2)
                context.stroke(line, with: faint, lineWidth: 1)
            }

            // Glyphs at segment centers
            let glyphRadius = (radius + innerRadius) / 2
            for (i, sign) in glyphs.enumerated() {
                let angle = (Double(i) / 12.0) * 2 * .pi - .pi / 2 + (.pi / 12.0)
                let point = CGPoint(x: center.x + cos(angle) * glyphRadius, y: center.y + sin(angle) * glyphRadius)
                let isHighlighted = sign == highlightedSign

                if isHighlighted {
                    // Soft outer glow.
                    var glow = Path()
                    let gr: CGFloat = 24
                    glow.addEllipse(in: CGRect(x: point.x - gr, y: point.y - gr, width: gr * 2, height: gr * 2))
                    context.fill(glow, with: .color(Theme.Colors.accent.opacity(0.12)))

                    // Highlighted disc with gold ring.
                    var dot = Path()
                    let r: CGFloat = 18
                    dot.addEllipse(in: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2))
                    context.fill(dot, with: .color(Theme.Colors.accent.opacity(0.22)))
                    context.stroke(dot, with: gold, lineWidth: 1.5)

                    // Connector line from center to the highlighted sign.
                    var connector = Path()
                    connector.move(to: center)
                    connector.addLine(to: point)
                    context.stroke(connector, with: gold, lineWidth: 1)
                }

                let resolved = context.resolve(
                    Text(Image(systemName: sign.symbolName))
                        .font(.system(size: isHighlighted ? 19 : 14, weight: isHighlighted ? .semibold : .regular))
                        .foregroundStyle(isHighlighted ? Theme.Colors.accent : Theme.Colors.textTertiary)
                )
                context.draw(resolved, at: point, anchor: .center)
            }

            // Center sun mark
            let sun = context.resolve(
                Text(Image(systemName: "sun.max.fill"))
                    .font(.system(size: 24))
                    .foregroundStyle(Theme.Colors.accent)
            )
            context.draw(sun, at: center, anchor: .center)
        }
        .background {
            RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                .fill(Theme.Colors.surface)
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                        .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
                }
        }
    }
}

// MARK: - Error Retry

private struct ErrorRetryView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(Theme.Colors.caution)
            Text("Bir şeyler ters gitti")
                .font(Theme.Typeface.serifHeadline())
                .foregroundStyle(Theme.Colors.textPrimary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
            GhostButton(title: "Tekrar Dene", systemImage: "arrow.clockwise", action: retry)
        }
        .frame(maxWidth: .infinity)
        .glassCard(padding: Theme.Metrics.cardPadding)
    }
}
