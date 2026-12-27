import SwiftUI
import SwiftData

/// Çok sayfalı, sinematik karşılama akışı.
/// Mevcut bir profil varsa onu düzenler; yoksa yeni bir `UserProfile` oluşturur.
struct OnboardingView: View {
    let existingProfile: UserProfile?

    @Environment(\.modelContext) private var context

    // Akış kontrolü
    @State private var step: Int = 0

    // Profil alanları
    @State private var name: String = ""
    @State private var birthDate: Date = Calendar.current.date(byAdding: .year, value: -25, to: .now) ?? .now
    @State private var knowsBirthTime: Bool = false
    @State private var birthTime: Date = .now
    @State private var birthPlace: String = ""
    @State private var relationshipStatus: RelationshipStatus = .single

    // Bildirim adımı durumu
    @State private var notificationsRequested = false

    // Hediye animasyonu
    @State private var giftRevealed = false

    private let lastStep = 4

    private var detectedZodiac: ZodiacSign? {
        ZodiacSign.from(date: birthDate)
    }

    var body: some View {
        ZStack {
            // Sayfalar
            TabView(selection: $step) {
                welcomePage.tag(0)
                featuresPage.tag(1)
                profilePage.tag(2)
                notificationsPage.tag(3)
                trustPage.tag(4)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut, value: step)

            // Alt kontrol çubuğu
            VStack {
                Spacer()
                bottomBar
            }
        }
        .falnameBackground()
        .onAppear(perform: loadExisting)
    }

    // MARK: - Sayfa 1: Karşılama

    private var welcomePage: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            Spacer()

            Image(systemName: "moon.stars.fill")
                .font(.system(size: 64))
                .foregroundStyle(Theme.accentGradient)
                .accessibilityHidden(true)

            Text("Falname")
                .font(Theme.Typeface.serifLargeTitle())
                .foregroundStyle(Theme.Colors.textPrimary)

            Text("Kaderin fısıltısına kulak ver.\nKahve telvenden rüyalarına, yıldızlardan kartlara…\nFalname seninle.")
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.Colors.textSecondary)
                .padding(.horizontal, Theme.Metrics.screenPadding)

            Spacer()
            Spacer()
        }
        .padding(Theme.Metrics.screenPadding)
    }

    // MARK: - Sayfa 2: Özellikler

    private var featuresPage: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            Spacer()

            Text("Dört kapı, sonsuz hikâye")
                .font(Theme.Typeface.serifTitle())
                .foregroundStyle(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Theme.Metrics.screenPadding)

            VStack(spacing: Theme.Metrics.spacing) {
                ForEach(ReadingType.allCases) { type in
                    featureRow(type)
                }
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)

            Spacer()
            Spacer()
        }
        .padding(Theme.Metrics.screenPadding)
    }

    private func featureRow(_ type: ReadingType) -> some View {
        HStack(spacing: Theme.Metrics.spacing) {
            Image(systemName: type.icon)
                .font(.title2)
                .frame(width: 44, height: 44)
                .foregroundStyle(Theme.Colors.accent)
                .background(Theme.Colors.surfaceRaised, in: RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(type.title)
                    .font(Theme.Typeface.serifHeadline())
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(type.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            Spacer()
        }
        .glassCard(padding: Theme.Metrics.cardPadding)
    }

    // MARK: - Sayfa 3: Profil kurulumu

    private var profilePage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
                Text("Seni tanıyalım")
                    .font(Theme.Typeface.serifTitle())
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .padding(.top, Theme.Metrics.spacing)

                Text("Fallarını sana özel yorumlayabilmemiz için birkaç ayrıntı.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.Colors.textSecondary)

                VStack(alignment: .leading, spacing: Theme.Metrics.spacing) {
                    fieldLabel("Adın")
                    TextField("Adını yaz", text: $name)
                        .textInputAutocapitalization(.words)
                        .padding()
                        .background(Theme.Colors.surfaceRaised, in: RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous))
                        .foregroundStyle(Theme.Colors.textPrimary)

                    fieldLabel("Doğum tarihin")
                    DatePicker("Doğum tarihi", selection: $birthDate, in: ...Date.now, displayedComponents: .date)
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .tint(Theme.Colors.accent)

                    if let zodiac = detectedZodiac {
                        HStack(spacing: 8) {
                            Image(systemName: zodiac.symbolName)
                                .foregroundStyle(Theme.Colors.accent)
                            Text("Burcun: \(zodiac.turkishName)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Text("· \(zodiac.element.rawValue)")
                                .font(.caption)
                                .foregroundStyle(Theme.Colors.textTertiary)
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .background(Theme.Colors.surface, in: Capsule())
                        .transition(.opacity)
                    }

                    Toggle("Doğum saatimi biliyorum", isOn: $knowsBirthTime)
                        .tint(Theme.Colors.accent)
                        .foregroundStyle(Theme.Colors.textPrimary)

                    if knowsBirthTime {
                        DatePicker("Doğum saati", selection: $birthTime, displayedComponents: .hourAndMinute)
                            .datePickerStyle(.compact)
                            .labelsHidden()
                            .tint(Theme.Colors.accent)
                            .transition(.opacity)
                    }

                    fieldLabel("Doğum yerin")
                    TextField("Şehir", text: $birthPlace)
                        .textInputAutocapitalization(.words)
                        .padding()
                        .background(Theme.Colors.surfaceRaised, in: RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous))
                        .foregroundStyle(Theme.Colors.textPrimary)

                    fieldLabel("İlişki durumun")
                    Menu {
                        ForEach(RelationshipStatus.allCases) { status in
                            Button(status.label) { relationshipStatus = status }
                        }
                    } label: {
                        HStack {
                            Text(relationshipStatus.label)
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption)
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }
                        .padding()
                        .background(Theme.Colors.surfaceRaised, in: RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadiusSmall, style: .continuous))
                    }
                }
                .glassCard(padding: Theme.Metrics.cardPadding)

                Spacer(minLength: 120)
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)
            .animation(.easeInOut, value: knowsBirthTime)
            .animation(.easeInOut, value: detectedZodiac)
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.Colors.textSecondary)
            .textCase(.uppercase)
    }

    // MARK: - Sayfa 4: Bildirim izni

    private var notificationsPage: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            Spacer()

            Image(systemName: "bell.badge.fill")
                .font(.system(size: 56))
                .foregroundStyle(Theme.accentGradient)
                .accessibilityHidden(true)

            Text("Falın hazır olunca\nhaber verelim mi?")
                .font(Theme.Typeface.serifTitle())
                .foregroundStyle(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)

            Text("Her gün falın hazır olduğunda sana nazikçe haber verelim mi? İstediğin an kapatabilirsin.")
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.Colors.textSecondary)
                .padding(.horizontal, Theme.Metrics.screenPadding)

            if notificationsRequested {
                Label("Harika, ayarlandı!", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.Colors.positive)
                    .padding(.top, 4)
            } else {
                PrimaryButton(title: "Evet, haber ver", systemImage: "bell.fill") {
                    Haptics.shared.light()
                    notificationsRequested = true
                    Task { await NotificationManager.shared.requestAuthorization() }
                }
                .padding(.horizontal, Theme.Metrics.screenPadding)
                .padding(.top, 8)

                Text("Bu adımı geçebilirsin.")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }

            Spacer()
            Spacer()
        }
        .padding(Theme.Metrics.screenPadding)
    }

    // MARK: - Sayfa 5: Güven & Hediye

    private var trustPage: some View {
        VStack(spacing: Theme.Metrics.spacing) {
            Spacer()

            ZStack {
                Image(systemName: "gift.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Theme.accentGradient)
                    .scaleEffect(giftRevealed ? 1 : 0.6)
                    .opacity(giftRevealed ? 1 : 0.3)

                // Parıltı patlaması
                Image(systemName: "sparkles")
                    .font(.system(size: 90, weight: .light))
                    .foregroundStyle(Theme.Colors.accent.opacity(0.35))
                    .scaleEffect(giftRevealed ? 1.2 : 0.2)
                    .opacity(giftRevealed ? 0 : 0.6)
                    .allowsHitTesting(false)
            }
            .accessibilityHidden(true)

            Text("Hoş geldin hediyesi")
                .font(Theme.Typeface.serifTitle())
                .foregroundStyle(Theme.Colors.textPrimary)

            // Hediye anı: jetonlar sayaç gibi belirir
            HStack(spacing: 8) {
                Image(systemName: "sparkle")
                    .foregroundStyle(Theme.accentGradient)
                Text("\(giftRevealed ? 5 : 0) jeton hediye")
                    .font(Theme.Typeface.serifTitle2())
                    .foregroundStyle(Theme.Colors.accent)
                    .contentTransition(.numericText())
                    .monospacedDigit()
            }
            .scaleEffect(giftRevealed ? 1 : 0.8)
            .opacity(giftRevealed ? 1 : 0)

            VStack(spacing: 14) {
                bonusRow(icon: "sparkles", title: "5 ücretsiz jeton", subtitle: "Başlamak için hediyemiz.")
                bonusRow(icon: "sun.max.fill", title: "Her gün 1 ücretsiz fal", subtitle: "Jetonun bitse bile günde bir fal hep senin.")
                bonusRow(icon: "checkmark.seal.fill", title: "Şeffaf & dürüst", subtitle: "Gizli ücret yok, beklenmedik kesinti yok. Ne ödediğini her zaman bilirsin.")
            }
            .padding(.horizontal, Theme.Metrics.screenPadding)

            Spacer()
            Spacer()
        }
        .padding(Theme.Metrics.screenPadding)
        .onChange(of: step) { _, newStep in
            if newStep == lastStep {
                giftRevealed = false
                Haptics.shared.success()
                withAnimation(.spring(response: 0.6, dampingFraction: 0.6)) {
                    giftRevealed = true
                }
            }
        }
    }

    private func bonusRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Metrics.spacing) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Theme.Colors.accent)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            Spacer()
        }
        .glassCard(padding: Theme.Metrics.cardPadding)
    }

    // MARK: - Alt çubuk

    private var bottomBar: some View {
        VStack(spacing: 12) {
            // Sayfa göstergesi
            HStack(spacing: 8) {
                ForEach(0...lastStep, id: \.self) { i in
                    Capsule()
                        .fill(i == step ? Theme.Colors.accent : Theme.Colors.hairline)
                        .frame(width: i == step ? 22 : 7, height: 7)
                        .animation(.spring(duration: 0.3), value: step)
                }
            }

            if step < lastStep {
                PrimaryButton(title: "Devam", systemImage: "arrow.right") {
                    Haptics.shared.light()
                    withAnimation { step += 1 }
                }
                .disabled(step == 2 && name.trimmingCharacters(in: .whitespaces).isEmpty)
                .opacity(step == 2 && name.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
            } else {
                PrimaryButton(title: "Başla", systemImage: "sparkles") {
                    finish()
                }
            }

            if step > 0 {
                GhostButton(title: "Geri", systemImage: "chevron.left") {
                    Haptics.shared.light()
                    withAnimation { step -= 1 }
                }
            }
        }
        .padding(.horizontal, Theme.Metrics.screenPadding)
        .padding(.bottom, Theme.Metrics.spacing)
    }

    // MARK: - Veri

    private func loadExisting() {
        guard let p = existingProfile else { return }
        name = p.name
        if let bd = p.birthDate { birthDate = bd }
        if let bt = p.birthTime {
            birthTime = bt
            knowsBirthTime = true
        }
        birthPlace = p.birthPlace
        relationshipStatus = RelationshipStatus(rawValue: p.relationshipStatusRaw) ?? .single
    }

    private func finish() {
        Haptics.shared.success()

        let profile: UserProfile
        if let existing = existingProfile {
            profile = existing
        } else {
            profile = UserProfile()
            context.insert(profile)
        }

        profile.name = name.trimmingCharacters(in: .whitespaces)
        profile.birthDate = birthDate
        profile.birthTime = knowsBirthTime ? birthTime : nil
        profile.birthPlace = birthPlace.trimmingCharacters(in: .whitespaces)
        profile.relationshipStatusRaw = relationshipStatus.rawValue
        profile.hasOnboarded = true

        try? context.save()
    }
}
