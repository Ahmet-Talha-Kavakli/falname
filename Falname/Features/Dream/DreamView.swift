import SwiftUI
import SwiftData

// MARK: - Result Models

struct DreamResult: Decodable {
    let genel: String
    let semboller: [DreamSymbol]?
    let mesaj: String
}

struct DreamSymbol: Decodable, Hashable {
    let isim: String
    let anlam: String
}

// MARK: - View Model

@Observable
@MainActor
final class DreamViewModel {
    var state: LoadState<DreamResult> = .idle
    var rawFallback: String? = nil

    func reset() {
        state = .idle
        rawFallback = nil
    }

    func interpret(name: String, dream: String, personaClause: String = "") async -> (result: DreamResult, raw: String)? {
        state = .loading
        rawFallback = nil

        let schema: JSONSchema = .object(
            properties: [
                "genel": .string(),
                "semboller": .array(of: .object(
                    properties: ["isim": .string(), "anlam": .string()],
                    required: ["isim", "anlam"]
                )),
                "mesaj": .string()
            ],
            required: ["genel", "mesaj"]
        )

        do {
            let raw = try await GeminiService.shared.generateJSON(
                system: Prompts.dreamSystem(),
                user: Prompts.dreamUser(name: name, dream: dream) + personaClause,
                schema: schema
            )

            if let data = raw.data(using: .utf8),
               let result = try? JSONDecoder().decode(DreamResult.self, from: data) {
                state = .success(result)
                Haptics.shared.reveal()
                return (result, raw)
            } else {
                rawFallback = raw
                let fallback = DreamResult(genel: raw, semboller: nil, mesaj: "")
                state = .success(fallback)
                Haptics.shared.reveal()
                return (fallback, raw)
            }
        } catch let error as GeminiError {
            state = .failure(error.errorDescription ?? "Bir hata oluştu.")
            return nil
        } catch {
            state = .failure(error.localizedDescription)
            return nil
        }
    }
}

// MARK: - Main View

struct DreamView: View {
    @Environment(CreditsManager.self) private var credits
    @Environment(StreakManager.self) private var streak
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]
    @Query(sort: \Reading.createdAt, order: .reverse) private var allReadings: [Reading]

    @State private var viewModel = DreamViewModel()
    @State private var dreamText: String = ""
    @State private var showPaywall = false
    @FocusState private var editorFocused: Bool

    private let themes = ["su", "yılan", "uçmak", "diş", "düğün", "ölüm"]
    private let minDreamLength = 15

    private var userName: String {
        profiles.first?.name ?? ""
    }

    private var trimmedDream: String {
        dreamText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var dreamReady: Bool {
        trimmedDream.count >= minDreamLength
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Metrics.spacing) {
                switch viewModel.state {
                case .idle:
                    inputSection
                case .loading:
                    loadingSection
                case .success(let result):
                    DreamResultView(result: result) {
                        resetAll()
                    }
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.96).combined(with: .opacity),
                        removal: .opacity
                    ))
                case .failure(let message):
                    failureSection(message)
                }
            }
            .padding(Theme.Metrics.screenPadding)
            .animation(.smooth(duration: 0.45), value: viewModel.state.isLoading)
        }
        .falnameBackground()
        .navigationTitle("Rüya Yorumu")
        .navigationBarTitleDisplayMode(.large)
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
    }

    // MARK: Input

    @ViewBuilder
    private var inputSection: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Gece sana ne fısıldadı?")
                    .font(Theme.Typeface.serifTitle())
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text("Rüyanı hatırladığın kadar, içtenlikle anlat. Sembolleri, duyguları ve geçen kişileri yazman tabirini derinleştirir.")
                    .font(.callout)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .glassCard(padding: Theme.Metrics.cardPadding)

            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Rüyanı anlat", icon: "moon.stars.fill")

                ZStack(alignment: .topLeading) {
                    if dreamText.isEmpty {
                        Text("Rüyanı anlat...")
                            .font(.body)
                            .foregroundStyle(Theme.Colors.textTertiary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 16)
                            .allowsHitTesting(false)
                    }

                    TextEditor(text: $dreamText)
                        .focused($editorFocused)
                        .font(.body)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 160)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                }
                .background(
                    RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                        .fill(Theme.Colors.surface)
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                                .strokeBorder(editorFocused ? Theme.Colors.accent : Theme.Colors.hairline, lineWidth: 1)
                        )
                )

                Text("\(trimmedDream.count) karakter")
                    .font(.caption2)
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .glassCard(padding: Theme.Metrics.cardPadding)

            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Sık görülen rüyalar", icon: "sparkles")
                FlowChips(items: themes) { theme in
                    appendTheme(theme)
                }
            }
            .glassCard(padding: Theme.Metrics.cardPadding)

            VStack(spacing: 8) {
                PrimaryButton(title: "Rüyamı Yorumla", systemImage: "sparkles") {
                    startInterpretation()
                }
                .disabled(!dreamReady)
                .opacity(dreamReady ? 1.0 : 0.5)

                if !trimmedDream.isEmpty && !dreamReady {
                    HStack(spacing: 6) {
                        Image(systemName: "info.circle")
                        Text("Rüyanı biraz daha anlat, böylece daha güzel bir tabir çıkar.")
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
                }
            }
            .animation(.smooth(duration: 0.25), value: dreamReady)
        }
    }

    // MARK: Loading

    @ViewBuilder
    private var loadingSection: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            MysticDreamLine(text: "Rüyan tabir ediliyor...")
            ReadingSkeleton()
        }
    }

    // MARK: Failure

    @ViewBuilder
    private func failureSection(_ message: String) -> some View {
        VStack(spacing: 18) {
            EmptyStateView(
                icon: "exclamationmark.triangle",
                title: "Rüya yorumlanamadı",
                message: message
            )
            if !trimmedDream.isEmpty {
                PrimaryButton(title: "Tekrar Dene", systemImage: "arrow.clockwise") {
                    startInterpretation()
                }
            }
            GhostButton(title: "Baştan Başla", systemImage: "arrow.uturn.backward") {
                resetAll()
            }
        }
        .glassCard(padding: Theme.Metrics.cardPadding)
    }

    // MARK: Actions

    private func appendTheme(_ theme: String) {
        Haptics.shared.light()
        if dreamText.isEmpty {
            dreamText = "Rüyamda \(theme) gördüm. "
        } else {
            let needsSpace = !dreamText.hasSuffix(" ") && !dreamText.hasSuffix("\n")
            dreamText += (needsSpace ? " " : "") + "\(theme) "
        }
    }

    private func startInterpretation() {
        editorFocused = false
        let dream = trimmedDream
        guard dreamReady else { return }

        guard credits.canRead else {
            Haptics.shared.medium()
            showPaywall = true
            return
        }
        guard let charge = credits.consumeReading() else {
            showPaywall = true
            return
        }
        Haptics.shared.medium()

        let name = userName
        let personaClause = Prompts.personaContext(
            PersonContext.build(
                profile: profiles.first,
                recent: Array(allReadings.prefix(5)),
                excluding: .dream
            )
        )
        Task {
            if let outcome = await viewModel.interpret(name: name, dream: dream, personaClause: personaClause) {
                saveReading(result: outcome.result, raw: outcome.raw, dream: dream)
                streak.registerActivity()
            } else {
                credits.refund(charge)
            }
        }
    }

    private func saveReading(result: DreamResult, raw: String, dream: String) {
        let title = shortTitle(from: dream)
        let combined = combinedText(from: result)
        let reading = Reading(
            type: .dream,
            titleText: title,
            inputText: dream,
            interpretation: combined,
            structuredJSON: raw,
            imageData: nil
        )
        context.insert(reading)
        try? context.save()
    }

    private func shortTitle(from dream: String) -> String {
        let collapsed = dream.replacingOccurrences(of: "\n", with: " ")
        if collapsed.count <= 40 {
            return collapsed
        }
        let idx = collapsed.index(collapsed.startIndex, offsetBy: 40)
        return String(collapsed[..<idx]).trimmingCharacters(in: .whitespaces) + "…"
    }

    private func combinedText(from r: DreamResult) -> String {
        var parts: [String] = []
        if !r.genel.isEmpty { parts.append("Rüyanın Anlamı\n\(r.genel)") }
        if let symbols = r.semboller, !symbols.isEmpty {
            let lines = symbols.map { "\($0.isim): \($0.anlam)" }.joined(separator: "\n")
            parts.append("Semboller\n\(lines)")
        }
        if !r.mesaj.isEmpty { parts.append("Sana Mesaj\n\(r.mesaj)") }
        return parts.joined(separator: "\n\n")
    }

    private func resetAll() {
        Haptics.shared.light()
        viewModel.reset()
        dreamText = ""
    }
}

// MARK: - Result View

private struct DreamResultView: View {
    let result: DreamResult
    let onReset: () -> Void

    private var shareText: String {
        var parts: [String] = []
        if !result.genel.isEmpty { parts.append("Rüyanın Anlamı\n\(result.genel)") }
        if let symbols = result.semboller, !symbols.isEmpty {
            let lines = symbols.map { "\($0.isim): \($0.anlam)" }.joined(separator: "\n")
            parts.append("Semboller\n\(lines)")
        }
        if !result.mesaj.isEmpty { parts.append("Sana Mesaj\n\(result.mesaj)") }
        let body = parts.joined(separator: "\n\n")
        return "🌙 Rüya Yorumum\n\n\(body)\n\n— Falname ile baktırdım"
    }

    var body: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            DreamSection(title: "Rüyanın Anlamı", icon: "moon.stars.fill", text: result.genel)

            if let symbols = result.semboller, !symbols.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Öne Çıkan Semboller", icon: "circle.hexagongrid.fill")
                    VStack(spacing: 10) {
                        ForEach(symbols, id: \.self) { symbol in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "sparkle")
                                    .font(.caption)
                                    .foregroundStyle(Theme.Colors.accent)
                                    .padding(.top, 3)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(symbol.isim)
                                        .font(Theme.Typeface.serifHeadline())
                                        .foregroundStyle(Theme.Colors.textPrimary)
                                    Text(symbol.anlam)
                                        .font(.callout)
                                        .foregroundStyle(Theme.Colors.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            if symbol != symbols.last {
                                Divider().overlay(Theme.Colors.hairline)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(padding: Theme.Metrics.cardPadding)
            }

            if !result.mesaj.isEmpty {
                DreamSection(title: "Sana Mesaj", icon: "envelope.open.fill", text: result.mesaj)
            }

            ShareLink(item: shareText) {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                    Text("Yorumu Paylaş")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.Colors.accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                        .fill(Theme.Colors.surface)
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                                .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
                        )
                )
            }
            .padding(.top, 4)

            PrimaryButton(title: "Yeni Rüya", systemImage: "plus") {
                onReset()
            }
            .padding(.top, 4)
        }
    }
}

private struct DreamSection: View {
    let title: String
    let icon: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: title, icon: icon)
            TypewriterText(
                text: text,
                font: .body,
                color: Theme.Colors.textSecondary
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: Theme.Metrics.cardPadding)
    }
}

// MARK: - Flow Chips

private struct FlowChips: View {
    let items: [String]
    let onTap: (String) -> Void

    private let columns = [GridItem(.adaptive(minimum: 80), spacing: 8)]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                Button {
                    onTap(item)
                } label: {
                    Text(item)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Theme.Colors.surface)
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Mystic animated line

private struct MysticDreamLine: View {
    let text: String
    @State private var glow = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "moon.stars.fill")
                .foregroundStyle(Theme.Colors.accent)
                .opacity(glow ? 1.0 : 0.45)
            Text(text)
                .font(Theme.Typeface.serifHeadline())
                .foregroundStyle(Theme.Colors.textPrimary)
                .opacity(glow ? 1.0 : 0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: Theme.Metrics.cardPadding)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                glow = true
            }
        }
    }
}
