import SwiftUI
import SwiftData

// MARK: - Local Result Types

struct CardMeaning: Decodable, Hashable {
    let isim: String
    let anlam: String
}

struct TarotResult: Decodable {
    let kartlar: [CardMeaning]?
    let sentez: String
    let tavsiye: String?
}

// MARK: - Stage

enum TarotStage {
    case intro
    case selection
    case result
}

// MARK: - ViewModel

@Observable
@MainActor
final class TarotViewModel {
    var stage: TarotStage = .intro
    var question: String = ""
    var spread: TarotSpread = .single

    var drawn: [DrawnCard] = []
    var revealedIndices: Set<Int> = []

    var state: LoadState<TarotResult> = .idle

    var showPaywall: Bool = false

    var allRevealed: Bool {
        !drawn.isEmpty && revealedIndices.count == drawn.count
    }

    func goToSelection() {
        drawn = []
        revealedIndices = []
        state = .idle
        stage = .selection
    }

    func shuffleAndDraw() {
        drawn = TarotDeck.draw(spread: spread)
        revealedIndices = []
        // Staggered reveal handled by the view via async reveal.
    }

    func reveal(index: Int) {
        guard index < drawn.count else { return }
        revealedIndices.insert(index)
    }

    func reset() {
        stage = .intro
        drawn = []
        revealedIndices = []
        state = .idle
        question = ""
    }

    // MARK: - Interpretation

    /// Fetches the interpretation, saves it on success, and returns `true` on
    /// success (`false` on failure) so the caller can refund / register streak.
    @discardableResult
    func fetchInterpretation(personaClause: String, context: ModelContext, onReveal: @escaping @MainActor () -> Void) async -> Bool {
        state = .loading
        let trimmedQuestion = question.trimmingCharacters(in: .whitespacesAndNewlines)
        let q: String? = trimmedQuestion.isEmpty ? nil : trimmedQuestion

        let cardStrings = drawn.map { $0.displayName + " - " + $0.positionLabel }

        let schema = JSONSchema.object(
            properties: [
                "kartlar": .array(of: .object(
                    properties: [
                        "isim": .string(),
                        "anlam": .string()
                    ],
                    required: ["isim", "anlam"]
                )),
                "sentez": .string(),
                "tavsiye": .string()
            ],
            required: ["sentez"]
        )

        do {
            let raw = try await GeminiService.shared.generateJSON(
                system: Prompts.tarotSystem(),
                user: Prompts.tarotUser(cards: cardStrings, question: q, spread: spread.rawValue) + personaClause,
                schema: schema,
                temperature: 0.85
            )

            let result: TarotResult
            if let data = raw.data(using: .utf8),
               let decoded = try? JSONDecoder().decode(TarotResult.self, from: data) {
                result = decoded
            } else {
                // Raw fallback
                result = TarotResult(kartlar: nil, sentez: raw, tavsiye: nil)
            }

            save(result: result, raw: raw, context: context)
            state = .success(result)
            onReveal()
            return true
        } catch let error as GeminiError {
            state = .failure(error.errorDescription ?? "Bir hata oluştu.")
            return false
        } catch {
            state = .failure("Kartların sırrı şu an çözülemedi. Lütfen tekrar dene.")
            return false
        }
    }

    private func save(result: TarotResult, raw: String, context: ModelContext) {
        var parts: [String] = []

        if let kartlar = result.kartlar, !kartlar.isEmpty {
            for c in kartlar {
                parts.append("\(c.isim)\n\(c.anlam)")
            }
        } else {
            for c in drawn {
                parts.append("\(c.displayName) (\(c.positionLabel))\n\(c.meaning)")
            }
        }

        parts.append("Sentez\n\(result.sentez)")
        if let tavsiye = result.tavsiye, !tavsiye.isEmpty {
            parts.append("Tavsiye\n\(tavsiye)")
        }

        let interpretation = parts.joined(separator: "\n\n")
        let trimmedQuestion = question.trimmingCharacters(in: .whitespacesAndNewlines)

        let reading = Reading(
            type: .tarot,
            titleText: "\(spread.rawValue) Açılımı",
            inputText: trimmedQuestion,
            interpretation: interpretation,
            structuredJSON: raw,
            imageData: nil
        )
        context.insert(reading)
        try? context.save()
    }
}

// MARK: - TarotView

struct TarotView: View {
    @Environment(CreditsManager.self) private var credits
    @Environment(StreakManager.self) private var streak
    @Environment(\.modelContext) private var context

    @Query private var profiles: [UserProfile]
    @Query(sort: \Reading.createdAt, order: .reverse) private var allReadings: [Reading]

    @State private var vm = TarotViewModel()
    @State private var revealTask: Task<Void, Never>?

    private var profile: UserProfile? { profiles.first }

    var body: some View {
        NavigationStack {
            ZStack {
                Group {
                    switch vm.stage {
                    case .intro:
                        introView
                    case .selection:
                        selectionView
                    case .result:
                        resultView
                    }
                }
            }
            .falnameBackground()
            .navigationTitle("Tarot")
            .sheet(isPresented: $vm.showPaywall) {
                PaywallView()
            }
        }
    }

    // MARK: Intro

    private var introView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Kartlar seni bekliyor")
                        .font(Theme.Typeface.serifTitle())
                        .foregroundStyle(Theme.Colors.textPrimary)

                    Text("Zihnini sakinleştir, bir nefes al. Aklındaki soruyu düşün ve hazır olduğunda kartlarını çek.")
                        .font(.body)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, Theme.Metrics.spacing)

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Açılım", icon: "rectangle.stack")

                    Picker("Açılım", selection: $vm.spread) {
                        ForEach(TarotSpread.allCases) { spread in
                            Text(spread.rawValue).tag(spread)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(vm.spread.subtitle)
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
                .glassCard(padding: Theme.Metrics.cardPadding)

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Sorman bir şey var mı?", icon: "questionmark.bubble")

                    TextField("İsteğe bağlı bir soru yaz...", text: $vm.question, axis: .vertical)
                        .lineLimit(1...4)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(Theme.Colors.surface, in: RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall))
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall)
                                .stroke(Theme.Colors.hairline, lineWidth: 1)
                        )
                        .foregroundStyle(Theme.Colors.textPrimary)
                }
                .glassCard(padding: Theme.Metrics.cardPadding)

                PrimaryButton(title: "Kartları Seç", systemImage: "sparkles") {
                    Haptics.shared.medium()
                    withAnimation(.smooth) {
                        vm.goToSelection()
                    }
                }
                .padding(.top, 4)
            }
            .padding(Theme.Metrics.screenPadding)
        }
    }

    // MARK: Selection

    private var selectionView: some View {
        ScrollView {
            VStack(spacing: Theme.Metrics.spacing) {
                VStack(spacing: 6) {
                    Text(vm.drawn.isEmpty ? "Karıştır ve çek" : "Kartların")
                        .font(Theme.Typeface.serifTitle2())
                        .foregroundStyle(Theme.Colors.textPrimary)

                    Text(vm.drawn.isEmpty
                         ? "Hazır olduğunda kartları karıştır."
                         : "Her bir kartı çevirmek için dokun.")
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
                .padding(.top, Theme.Metrics.spacing)

                if vm.drawn.isEmpty {
                    deckPreview
                        .padding(.vertical, 32)

                    PrimaryButton(title: "Karıştır ve Çek", systemImage: "shuffle") {
                        Haptics.shared.medium()
                        withAnimation(.smooth) {
                            vm.shuffleAndDraw()
                        }
                        staggeredReveal()
                    }
                } else {
                    cardsRow
                        .padding(.vertical, 24)

                    if vm.allRevealed {
                        interpretationGate
                    } else {
                        Text("Çevirmek için kartlara dokun")
                            .font(.footnote)
                            .foregroundStyle(Theme.Colors.textTertiary)
                            .transition(.opacity)
                    }
                }

                GhostButton(title: "Vazgeç", systemImage: "chevron.left") {
                    Haptics.shared.light()
                    withAnimation(.smooth) {
                        vm.reset()
                    }
                }
                .padding(.top, 8)
            }
            .padding(Theme.Metrics.screenPadding)
        }
    }

    private var deckPreview: some View {
        ZStack {
            ForEach(0..<5, id: \.self) { i in
                TarotCardBack()
                    .frame(width: 120, height: 184)
                    .rotationEffect(.degrees(Double(i - 2) * 6))
                    .offset(x: CGFloat(i - 2) * 14)
                    .shadow(color: .black.opacity(0.4), radius: 8, y: 6)
            }
        }
        .frame(height: 220)
    }

    private var cardsRow: some View {
        HStack(spacing: vm.drawn.count > 2 ? 10 : 16) {
            ForEach(Array(vm.drawn.enumerated()), id: \.element.id) { index, drawnCard in
                TarotCardView(
                    drawnCard: drawnCard,
                    isRevealed: vm.revealedIndices.contains(index)
                )
                .frame(maxWidth: vm.drawn.count > 2 ? 108 : 150)
                .onTapGesture {
                    guard !vm.revealedIndices.contains(index) else { return }
                    Haptics.shared.cardFlip()
                    withAnimation(.spring(response: 0.6, dampingFraction: 0.75)) {
                        vm.reveal(index: index)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var interpretationGate: some View {
        switch vm.state {
        case .loading:
            VStack(spacing: 16) {
                ReadingSkeleton()
                Text("Kartların sırrı çözülüyor...")
                    .font(.subheadline)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            .transition(.opacity)

        case .failure(let message):
            VStack(spacing: 14) {
                EmptyStateView(
                    icon: "exclamationmark.triangle",
                    title: "Bir şeyler ters gitti",
                    message: message
                )
                PrimaryButton(title: "Tekrar Dene", systemImage: "arrow.clockwise") {
                    Haptics.shared.light()
                    requestInterpretation()
                }
            }
            .transition(.opacity)

        default:
            PrimaryButton(title: "Yorumu Getir", systemImage: "sparkles") {
                Haptics.shared.medium()
                requestInterpretation()
            }
            .transition(.opacity)
        }
    }

    // MARK: Result

    private var resultView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
                // Small face-up cards
                HStack(spacing: 12) {
                    ForEach(vm.drawn) { drawnCard in
                        VStack(spacing: 6) {
                            TarotCardFace(drawnCard: drawnCard, compact: true)
                                .frame(width: 76, height: 116)
                            Text(drawnCard.positionLabel)
                                .font(.caption2)
                                .foregroundStyle(Theme.Colors.textTertiary)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, Theme.Metrics.spacing)

                if let result = vm.state.value {
                    // Per-card meanings
                    if let kartlar = result.kartlar, !kartlar.isEmpty {
                        SectionHeader(title: "Kartların Anlamı", icon: "rectangle.stack")
                        ForEach(kartlar, id: \.self) { meaning in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(meaning.isim)
                                    .font(Theme.Typeface.serifHeadline())
                                    .foregroundStyle(Theme.Colors.textPrimary)
                                Text(meaning.anlam)
                                    .font(.body)
                                    .foregroundStyle(Theme.Colors.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glassCard(padding: Theme.Metrics.cardPadding)
                        }
                    }

                    // Sentez
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Sentez", icon: "sparkles")
                        TypewriterText(
                            text: result.sentez,
                            font: .body,
                            color: Theme.Colors.textPrimary
                        )
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(padding: Theme.Metrics.cardPadding)

                    // Tavsiye
                    if let tavsiye = result.tavsiye, !tavsiye.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionHeader(title: "Tavsiye", icon: "leaf")
                            TypewriterText(
                                text: tavsiye,
                                font: .body,
                                color: Theme.Colors.textSecondary
                            )
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard(padding: Theme.Metrics.cardPadding)
                    }
                }

                PrimaryButton(title: "Yeni Açılım", systemImage: "arrow.clockwise") {
                    Haptics.shared.light()
                    withAnimation(.smooth) {
                        vm.reset()
                    }
                }
                .padding(.top, 8)
            }
            .padding(Theme.Metrics.screenPadding)
        }
    }

    // MARK: - Actions

    private func staggeredReveal() {
        revealTask?.cancel()
        revealTask = Task { @MainActor in
            // Initial settle before the first flip.
            try? await Task.sleep(for: .seconds(0.3))
            for index in vm.drawn.indices {
                if Task.isCancelled { return }
                Haptics.shared.cardFlip()
                withAnimation(.spring(response: 0.6, dampingFraction: 0.75)) {
                    vm.reveal(index: index)
                }
                try? await Task.sleep(for: .seconds(0.45))
            }
        }
    }

    private func requestInterpretation() {
        guard credits.canRead else {
            vm.showPaywall = true
            return
        }
        guard let charge = credits.consumeReading() else {
            vm.showPaywall = true
            return
        }
        runInterpretation(charge: charge)
    }

    private func runInterpretation(charge: CreditsManager.Charge?) {
        let personaClause = Prompts.personaContext(
            PersonContext.build(
                profile: profile,
                recent: Array(allReadings.prefix(5)),
                excluding: .tarot
            )
        )
        Task {
            let ok = await vm.fetchInterpretation(personaClause: personaClause, context: context) {
                Haptics.shared.reveal()
                withAnimation(.smooth) {
                    vm.stage = .result
                }
            }
            if ok {
                streak.registerActivity()
            } else {
                credits.refund(charge)
            }
        }
    }
}

// MARK: - TarotCardView (flip)

struct TarotCardView: View {
    let drawnCard: DrawnCard
    let isRevealed: Bool

    private var rotation: Double { isRevealed ? 180 : 0 }

    var body: some View {
        ZStack {
            // Back (visible while rotation < 90)
            TarotCardBack()
                .opacity(rotation < 90 ? 1 : 0)

            // Face (visible while rotation >= 90), counter-rotated so it reads correctly
            TarotCardFace(drawnCard: drawnCard, compact: false)
                .opacity(rotation >= 90 ? 1 : 0)
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
        }
        .aspectRatio(0.65, contentMode: .fit)
        .rotation3DEffect(.degrees(rotation), axis: (x: 0, y: 1, z: 0))
        .shadow(color: .black.opacity(0.4), radius: 10, y: 8)
    }
}

// MARK: - TarotCardBack

struct TarotCardBack: View {
    private var shape: some Shape {
        RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
    }

    var body: some View {
        ZStack {
            // AI-generated ornate card back art.
            Image(TarotCard.backImageName)
                .resizable()
                .aspectRatio(contentMode: .fill)
        }
        .clipShape(shape)
        // Subtle inset gold frame.
        .overlay(
            shape
                .stroke(Theme.Colors.accent.opacity(0.55), lineWidth: 1)
                .padding(6)
        )
        // Outer hairline edge.
        .overlay(
            shape.stroke(Theme.Colors.hairline, lineWidth: 1)
        )
    }
}

// MARK: - TarotCardFace

struct TarotCardFace: View {
    let drawnCard: DrawnCard
    var compact: Bool = false

    private var card: TarotCard { drawnCard.card }

    private var shape: some Shape {
        RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // AI-generated card face art. Rotated 180° when reversed for authenticity.
            Image(card.imageName)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .rotationEffect(.degrees(drawnCard.isReversed ? 180 : 0))
                // SF Symbol fallback sits behind the art so missing assets still read.
                .background {
                    ZStack {
                        Theme.Colors.surface
                        Image(systemName: card.symbol)
                            .font(.system(size: compact ? 24 : 44, weight: .light))
                            .foregroundStyle(Theme.accentGradient)
                            .rotationEffect(.degrees(drawnCard.isReversed ? 180 : 0))
                    }
                }

            // Bottom gradient scrim caption: name + position label.
            VStack(spacing: compact ? 1 : 4) {
                if !compact {
                    Text(drawnCard.positionLabel)
                        .font(.caption2)
                        .foregroundStyle(Theme.Colors.textTertiary)
                        .textCase(.uppercase)
                }

                Text(card.turkishName)
                    .font(compact ? .caption2 : Theme.Typeface.serifHeadline())
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)

                if drawnCard.isReversed && !compact {
                    Text("Ters")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.Colors.caution)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.Colors.caution.opacity(0.15), in: Capsule())
                }
            }
            .padding(.horizontal, compact ? 4 : 10)
            .padding(.bottom, compact ? 6 : 12)
            .padding(.top, compact ? 14 : 28)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(
                    colors: [.clear, .black.opacity(0.65), .black.opacity(0.85)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
        .clipShape(shape)
        .overlay(
            shape.stroke(Theme.Colors.accent.opacity(0.4), lineWidth: 1)
        )
        .overlay(alignment: .topTrailing) {
            if drawnCard.isReversed && compact {
                Image(systemName: "arrow.uturn.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.Colors.caution)
                    .padding(5)
            }
        }
    }
}
