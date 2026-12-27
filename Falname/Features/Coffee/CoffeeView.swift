import SwiftUI
import SwiftData
import PhotosUI
import UIKit

// MARK: - Result Models

struct CoffeeReadingResult: Decodable {
    let genel: String
    let ask: String
    let paraIs: String
    let saglik: String
    let yakinGelecek: String
    let dilek: String?
    let semboller: [CoffeeSymbol]?
    let sansSkoru: Int?
}

struct CoffeeSymbol: Decodable, Hashable {
    let isim: String
    let anlam: String
}

// MARK: - View Model

@Observable
@MainActor
final class CoffeeViewModel {
    var state: LoadState<CoffeeReadingResult> = .idle
    var rawFallback: String? = nil

    func reset() {
        state = .idle
        rawFallback = nil
    }

    func interpret(name: String, intention: String, image: UIImage, personaClause: String = "") async -> (result: CoffeeReadingResult, raw: String)? {
        state = .loading
        rawFallback = nil

        let schema: JSONSchema = .object(
            properties: [
                "genel": .string(),
                "ask": .string(),
                "paraIs": .string(),
                "saglik": .string(),
                "yakinGelecek": .string(),
                "dilek": .string(),
                "semboller": .array(of: .object(
                    properties: ["isim": .string(), "anlam": .string()],
                    required: ["isim", "anlam"]
                )),
                "sansSkoru": .integer(min: 0, max: 100)
            ],
            required: ["genel", "ask", "paraIs", "saglik", "yakinGelecek"]
        )

        let trimmedIntention = intention.trimmingCharacters(in: .whitespacesAndNewlines)
        let intentionArg = trimmedIntention.isEmpty ? nil : trimmedIntention

        do {
            let raw = try await GeminiService.shared.generateFromImage(
                system: Prompts.coffeeSystem(),
                user: Prompts.coffeeUser(name: name, intention: intentionArg) + personaClause,
                image: image,
                schema: schema
            )

            if let data = raw.data(using: .utf8),
               let result = try? JSONDecoder().decode(CoffeeReadingResult.self, from: data) {
                state = .success(result)
                Haptics.shared.reveal()
                return (result, raw)
            } else {
                // Decode failed — fall back to raw text
                rawFallback = raw
                let fallback = CoffeeReadingResult(
                    genel: raw,
                    ask: "",
                    paraIs: "",
                    saglik: "",
                    yakinGelecek: "",
                    dilek: nil,
                    semboller: nil,
                    sansSkoru: nil
                )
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

// MARK: - Camera Picker

struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker

        init(_ parent: CameraPicker) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImage(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - Main View

struct CoffeeView: View {
    @Environment(CreditsManager.self) private var credits
    @Environment(StreakManager.self) private var streak
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]
    @Query(sort: \Reading.createdAt, order: .reverse) private var allReadings: [Reading]

    @State private var viewModel = CoffeeViewModel()

    @State private var intention: String = ""
    @State private var selectedImage: UIImage? = nil
    @State private var photoItem: PhotosPickerItem? = nil

    @State private var showCamera = false
    @State private var showPaywall = false

    private var userName: String {
        profiles.first?.name ?? ""
    }

    private var cameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Metrics.spacing) {
                switch viewModel.state {
                case .idle:
                    introSection
                case .loading:
                    loadingSection
                case .success(let result):
                    CoffeeResultView(result: result, image: selectedImage) {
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
        .navigationTitle("Kahve Falı")
        .navigationBarTitleDisplayMode(.large)
        .sheet(isPresented: $showCamera) {
            CameraPicker { image in
                selectedImage = image
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
        .onChange(of: photoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    await MainActor.run { selectedImage = image }
                }
            }
        }
    }

    // MARK: Intro

    @ViewBuilder
    private var introSection: some View {
        VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Fincanını oku, geleceğini gör")
                    .font(Theme.Typeface.serifTitle())
                    .foregroundStyle(Theme.Colors.textPrimary)

                Text("Kahveni iç, içinden bir dilek tut, fincanı tabağın üstüne kapat ve biraz beklet. Sonra telvenin çizdiği yolları görmem için bir fotoğrafını çek.")
                    .font(.callout)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .glassCard(padding: Theme.Metrics.cardPadding)

            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Merak ettiğin konu", icon: "sparkles")
                TextField("Aşk, iş, sağlık... (isteğe bağlı)", text: $intention, axis: .vertical)
                    .textInputAutocapitalization(.sentences)
                    .font(.body)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous)
                            .fill(Theme.Colors.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous)
                                    .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
                            )
                    )
            }
            .glassCard(padding: Theme.Metrics.cardPadding)

            if let image = selectedImage {
                previewSection(image)
            } else {
                photoPickerSection
            }
        }
    }

    @ViewBuilder
    private var photoPickerSection: some View {
        VStack(spacing: 14) {
            SectionHeader(title: "Fincanın fotoğrafı", icon: "camera.viewfinder")

            ZStack {
                RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                    .fill(Theme.Colors.surface)
                    .frame(height: 180)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 6]))
                            .foregroundStyle(Theme.Colors.hairline)
                    )

                VStack(spacing: 8) {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(Theme.Colors.accent)
                    Text("Henüz bir fotoğraf seçmedin")
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
            }

            VStack(spacing: 12) {
                PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                    HStack {
                        Image(systemName: "photo.on.rectangle.angled")
                        Text("Galeriden Seç")
                    }
                    .font(.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                            .fill(Theme.Colors.surfaceRaised)
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                                    .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
                            )
                    )
                }

                if cameraAvailable {
                    Button {
                        Haptics.shared.light()
                        showCamera = true
                    } label: {
                        HStack {
                            Image(systemName: "camera.fill")
                            Text("Fotoğraf Çek")
                        }
                        .font(.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                                .fill(Theme.Colors.surfaceRaised)
                                .overlay(
                                    RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                                        .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
                                )
                        )
                    }
                }
            }
        }
        .glassCard(padding: Theme.Metrics.cardPadding)
    }

    @ViewBuilder
    private func previewSection(_ image: UIImage) -> some View {
        VStack(spacing: 16) {
            SectionHeader(title: "Fincanın hazır", icon: "checkmark.seal.fill")

            ZStack {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 280)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous))

                // Guide ring overlay
                Circle()
                    .strokeBorder(Theme.accentGradient, lineWidth: 2)
                    .frame(width: 200, height: 200)
                    .opacity(0.7)
                    .blendMode(.screen)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 280)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                    .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
            )

            PrimaryButton(title: "Falımı Yorumla", systemImage: "sparkles") {
                startInterpretation(image: image)
            }

            GhostButton(title: "Başka Fotoğraf", systemImage: "arrow.triangle.2.circlepath") {
                Haptics.shared.light()
                selectedImage = nil
                photoItem = nil
            }
        }
        .glassCard(padding: Theme.Metrics.cardPadding)
    }

    // MARK: Loading

    @ViewBuilder
    private var loadingSection: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            MysticLine(text: "Fincanın okunuyor...")
            ReadingSkeleton()
        }
    }

    // MARK: Failure

    @ViewBuilder
    private func failureSection(_ message: String) -> some View {
        VStack(spacing: 18) {
            EmptyStateView(
                icon: "exclamationmark.triangle",
                title: "Fal okunamadı",
                message: message
            )
            if let image = selectedImage {
                PrimaryButton(title: "Tekrar Dene", systemImage: "arrow.clockwise") {
                    startInterpretation(image: image)
                }
            }
            GhostButton(title: "Baştan Başla", systemImage: "arrow.uturn.backward") {
                resetAll()
            }
        }
        .glassCard(padding: Theme.Metrics.cardPadding)
    }

    // MARK: Actions

    private func startInterpretation(image: UIImage) {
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
        let intentionText = intention
        let personaClause = Prompts.personaContext(
            PersonContext.build(
                profile: profiles.first,
                recent: Array(allReadings.prefix(5)),
                excluding: .coffee
            )
        )

        Task {
            if let outcome = await viewModel.interpret(name: name, intention: intentionText, image: image, personaClause: personaClause) {
                saveReading(result: outcome.result, raw: outcome.raw, image: image, intention: intentionText)
                streak.registerActivity()
            } else {
                credits.refund(charge)
            }
        }
    }

    private func saveReading(result: CoffeeReadingResult, raw: String, image: UIImage, intention: String) {
        let trimmed = intention.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = trimmed.isEmpty ? "Kahve Falı" : "Kahve Falı · \(trimmed)"
        let combined = combinedText(from: result)
        let jpeg = image.jpegData(compressionQuality: 0.7)

        let reading = Reading(
            type: .coffee,
            titleText: title,
            inputText: trimmed,
            interpretation: combined,
            structuredJSON: raw,
            imageData: jpeg
        )
        context.insert(reading)
        try? context.save()
    }

    private func combinedText(from r: CoffeeReadingResult) -> String {
        var parts: [String] = []
        if !r.genel.isEmpty { parts.append("Genel\n\(r.genel)") }
        if !r.ask.isEmpty { parts.append("Aşk\n\(r.ask)") }
        if !r.paraIs.isEmpty { parts.append("Para & İş\n\(r.paraIs)") }
        if !r.saglik.isEmpty { parts.append("Sağlık\n\(r.saglik)") }
        if !r.yakinGelecek.isEmpty { parts.append("Yakın Gelecek\n\(r.yakinGelecek)") }
        if let dilek = r.dilek, !dilek.isEmpty { parts.append("Dileğin\n\(dilek)") }
        return parts.joined(separator: "\n\n")
    }

    private func resetAll() {
        Haptics.shared.light()
        viewModel.reset()
        selectedImage = nil
        photoItem = nil
        intention = ""
    }
}

// MARK: - Result View

private struct CoffeeResultView: View {
    let result: CoffeeReadingResult
    let image: UIImage?
    let onReset: () -> Void

    private var shareText: String {
        var parts: [String] = []
        if !result.genel.isEmpty { parts.append("Genel\n\(result.genel)") }
        if !result.ask.isEmpty { parts.append("Aşk\n\(result.ask)") }
        if !result.paraIs.isEmpty { parts.append("Para & İş\n\(result.paraIs)") }
        if !result.saglik.isEmpty { parts.append("Sağlık\n\(result.saglik)") }
        if !result.yakinGelecek.isEmpty { parts.append("Yakın Gelecek\n\(result.yakinGelecek)") }
        if let dilek = result.dilek, !dilek.isEmpty { parts.append("Dileğin\n\(dilek)") }
        let body = parts.joined(separator: "\n\n")
        return "☕️ Kahve Falım\n\n\(body)\n\n— Falname ile baktırdım"
    }

    var body: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 160)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                            .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
                    )
            }

            if let score = result.sansSkoru {
                LuckGauge(score: score)
            }

            CoffeeSection(title: "Genel", icon: "sparkles", text: result.genel)

            if !result.ask.isEmpty {
                CoffeeSection(title: "Aşk", icon: "heart.fill", text: result.ask)
            }
            if !result.paraIs.isEmpty {
                CoffeeSection(title: "Para & İş", icon: "briefcase.fill", text: result.paraIs)
            }
            if !result.saglik.isEmpty {
                CoffeeSection(title: "Sağlık", icon: "leaf.fill", text: result.saglik)
            }
            if !result.yakinGelecek.isEmpty {
                CoffeeSection(title: "Yakın Gelecek", icon: "clock.fill", text: result.yakinGelecek)
            }
            if let dilek = result.dilek, !dilek.isEmpty {
                CoffeeSection(title: "Dileğin", icon: "star.fill", text: dilek)
            }

            if let symbols = result.semboller, !symbols.isEmpty {
                SymbolsCard(symbols: symbols)
            }

            ShareLink(item: shareText) {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                    Text("Falı Paylaş")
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

            PrimaryButton(title: "Yeni Fal", systemImage: "plus") {
                onReset()
            }
            .padding(.top, 4)
        }
    }
}

private struct CoffeeSection: View {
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

private struct SymbolsCard: View {
    let symbols: [CoffeeSymbol]

    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 10)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Semboller", icon: "circle.hexagongrid.fill")
            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(symbols, id: \.self) { symbol in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(symbol.isim)
                            .font(Theme.Typeface.serifHeadline())
                            .foregroundStyle(Theme.Colors.accent)
                        Text(symbol.anlam)
                            .font(.caption)
                            .foregroundStyle(Theme.Colors.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous)
                            .fill(Theme.Colors.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous)
                                    .strokeBorder(Theme.Colors.hairline, lineWidth: 1)
                            )
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: Theme.Metrics.cardPadding)
    }
}

private struct LuckGauge: View {
    let score: Int

    @State private var animatedValue: Double = 0

    private var target: Double {
        Double(min(max(score, 0), 100))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionHeader(title: "Şans Skoru", icon: "wand.and.stars")
                Spacer()
                Text("\(Int(animatedValue.rounded()))")
                    .font(Theme.Typeface.serifTitle2())
                    .foregroundStyle(Theme.Colors.accent)
                    .contentTransition(.numericText())
                    .monospacedDigit()
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.Colors.surface)
                    Capsule()
                        .fill(Theme.accentGradient)
                        .frame(width: geo.size.width * (animatedValue / 100.0))
                }
            }
            .frame(height: 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: Theme.Metrics.cardPadding)
        .onAppear {
            withAnimation(.easeOut(duration: 1.0)) {
                animatedValue = target
            }
        }
    }
}

// MARK: - Mystic animated line

private struct MysticLine: View {
    let text: String
    @State private var glow = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "cup.and.saucer.fill")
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
