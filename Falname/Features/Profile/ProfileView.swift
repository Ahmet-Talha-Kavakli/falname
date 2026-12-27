import SwiftUI
import SwiftData

/// "Profil" sekmesi — kullanıcı bilgileri, jeton/premium durumu ve şeffaflık notları.
struct ProfileView: View {
    @Environment(\.modelContext) private var context
    @Environment(CreditsManager.self) private var credits
    @Environment(Store.self) private var store
    @Environment(StreakManager.self) private var streak

    @Query private var profiles: [UserProfile]
    @Query private var allReadings: [Reading]

    @State private var showPaywall = false
    @State private var isRestoring = false

    // Düzenlenebilir alanlar
    @State private var name: String = ""
    @State private var birthDate: Date = .now
    @State private var knowsBirthTime: Bool = false
    @State private var birthTime: Date = .now
    @State private var birthPlace: String = ""
    @State private var relationshipStatus: RelationshipStatus = .single
    @State private var loaded = false

    // Bildirimler
    @State private var dailyReminderOn = false

    // Hesap & veri
    @State private var showDeleteAllConfirm = false

    private var profile: UserProfile? { profiles.first }

    private var detectedZodiac: ZodiacSign? { ZodiacSign.from(date: birthDate) }

    private var appVersion: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        List {
            headerSection
            profileFormSection
            creditsSection
            notificationsSection
            accountSection
            settingsSection
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .falnameBackground()
        .navigationTitle("Profil")
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .onAppear(perform: loadProfile)
        .onDisappear(perform: persist)
        // Tarih/seçici değişiklikleri anında kaydedilir; metin alanları commit/onDisappear'da.
        .onChange(of: birthDate) { _, _ in persist() }
        .onChange(of: knowsBirthTime) { _, _ in persist() }
        .onChange(of: birthTime) { _, _ in persist() }
        .onChange(of: relationshipStatus) { _, _ in persist() }
        .confirmationDialog(
            "Tüm fallarını silmek istediğine emin misin?",
            isPresented: $showDeleteAllConfirm,
            titleVisibility: .visible
        ) {
            Button("Hepsini sil", role: .destructive) { deleteAllReadings() }
            Button("Vazgeç", role: .cancel) { }
        } message: {
            Text("\(allReadings.count) fal kalıcı olarak silinecek. Bu işlem geri alınamaz.")
        }
    }

    // MARK: - Başlık

    private var headerSection: some View {
        Section {
            HStack(spacing: Theme.Metrics.spacing) {
                Image(systemName: profile?.zodiac?.symbolName ?? "person.crop.circle")
                    .font(.system(size: 36))
                    .foregroundStyle(Theme.accentGradient)
                    .frame(width: 64, height: 64)
                    .background(Theme.Colors.surfaceRaised, in: Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(name.isEmpty ? "Misafir" : name)
                        .font(Theme.Typeface.serifTitle2())
                        .foregroundStyle(Theme.Colors.textPrimary)
                    if let zodiac = profile?.zodiac {
                        Text("\(zodiac.turkishName) · \(zodiac.dateRangeText)")
                            .font(.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    } else {
                        Text("Burcunu görmek için doğum tarihini ekle")
                            .font(.caption)
                            .foregroundStyle(Theme.Colors.textTertiary)
                    }
                }
                Spacer()
            }
            .padding(.vertical, 6)
            .listRowBackground(Color.clear)
        }
    }

    // MARK: - Profil formu

    private var profileFormSection: some View {
        Section {
            HStack {
                Text("Ad")
                    .foregroundStyle(Theme.Colors.textSecondary)
                Spacer()
                TextField("Adın", text: $name)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.words)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .submitLabel(.done)
                    .onSubmit { persist() }
            }

            DatePicker("Doğum tarihi", selection: $birthDate, in: ...Date.now, displayedComponents: .date)
                .tint(Theme.Colors.accent)
                .foregroundStyle(Theme.Colors.textPrimary)

            if let zodiac = detectedZodiac {
                HStack(spacing: 8) {
                    Image(systemName: zodiac.symbolName)
                        .foregroundStyle(Theme.Colors.accent)
                    Text("Burcun: \(zodiac.turkishName)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer()
                    Text(zodiac.element.rawValue)
                        .font(.caption)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
            }

            Toggle("Doğum saatimi biliyorum", isOn: $knowsBirthTime)
                .tint(Theme.Colors.accent)
                .foregroundStyle(Theme.Colors.textPrimary)

            if knowsBirthTime {
                DatePicker("Doğum saati", selection: $birthTime, displayedComponents: .hourAndMinute)
                    .tint(Theme.Colors.accent)
                    .foregroundStyle(Theme.Colors.textPrimary)
            }

            HStack {
                Text("Doğum yeri")
                    .foregroundStyle(Theme.Colors.textSecondary)
                Spacer()
                TextField("Şehir", text: $birthPlace)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.words)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .submitLabel(.done)
                    .onSubmit { persist() }
            }

            Picker("İlişki durumu", selection: $relationshipStatus) {
                ForEach(RelationshipStatus.allCases) { status in
                    Text(status.label).tag(status)
                }
            }
            .tint(Theme.Colors.accent)
            .foregroundStyle(Theme.Colors.textPrimary)
        } header: {
            Text("Bilgilerim")
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .listRowBackground(Theme.Colors.surface)
    }

    // MARK: - Jeton / Premium

    private var creditsSection: some View {
        Section {
            HStack {
                Label("Jetonların", systemImage: "circle.hexagongrid.fill")
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer()
                Text("\(credits.credits)")
                    .font(.headline)
                    .foregroundStyle(Theme.Colors.accent)
            }

            HStack {
                Label("Günlük serin", systemImage: "flame.fill")
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer()
                Text(streak.current > 0 ? "\(streak.current) gün · Rekor \(streak.best)" : "Henüz seri yok")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(streak.current > 0 ? Theme.Colors.accent : Theme.Colors.textSecondary)
            }

            HStack {
                Label("Üyelik", systemImage: store.isPremium ? "crown.fill" : "crown")
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer()
                Text(store.isPremium ? "Premium" : "Ücretsiz")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(store.isPremium ? Theme.Colors.accent : Theme.Colors.textSecondary)
            }

            Button {
                Haptics.shared.light()
                showPaywall = true
            } label: {
                Label(store.isPremium ? "Jeton Al" : "Premium'a Geç", systemImage: "sparkles")
                    .foregroundStyle(Theme.Colors.accent)
            }

            Button {
                restore()
            } label: {
                HStack {
                    Label("Satın Alımları Geri Yükle", systemImage: "arrow.clockwise")
                        .foregroundStyle(Theme.Colors.textPrimary)
                    if isRestoring {
                        Spacer()
                        ProgressView().tint(Theme.Colors.accent)
                    }
                }
            }
            .disabled(isRestoring)
        } header: {
            Text("Jeton & Üyelik")
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .listRowBackground(Theme.Colors.surface)
    }

    // MARK: - Bildirimler

    private var notificationsSection: some View {
        Section {
            Toggle(isOn: $dailyReminderOn) {
                Label("Günlük fal hatırlatması", systemImage: "bell.badge.fill")
                    .foregroundStyle(Theme.Colors.textPrimary)
            }
            .tint(Theme.Colors.accent)
            .onChange(of: dailyReminderOn) { _, isOn in
                if isOn {
                    Task {
                        let granted = await NotificationManager.shared.requestAuthorization()
                        await MainActor.run {
                            if granted {
                                NotificationManager.shared.scheduleDailyReminder()
                            } else {
                                // İzin verilmediyse anahtarı geri al.
                                dailyReminderOn = false
                            }
                        }
                    }
                } else {
                    NotificationManager.shared.cancelDailyReminder()
                }
            }

            if dailyReminderOn && !NotificationManager.shared.isAuthorized {
                Text("Bildirim izni kapalı. Ayarlar'dan açabilirsin.")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.caution)
            }
        } header: {
            Text("Bildirimler")
                .foregroundStyle(Theme.Colors.textSecondary)
        } footer: {
            Text("Her gün ücretsiz falın hazır olduğunda nazikçe haber veririz.")
                .font(.caption2)
                .foregroundStyle(Theme.Colors.textTertiary)
        }
        .listRowBackground(Theme.Colors.surface)
    }

    // MARK: - Hesap & Veri

    private var accountSection: some View {
        Section {
            Button(role: .destructive) {
                Haptics.shared.medium()
                showDeleteAllConfirm = true
            } label: {
                Label("Tüm fallarımı sil", systemImage: "trash")
            }
            .disabled(allReadings.isEmpty)
        } header: {
            Text("Hesap & Veri")
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .listRowBackground(Theme.Colors.surface)
    }

    // MARK: - Ayarlar

    private var settingsSection: some View {
        Section {
            DisclosureGroup {
                Text("Falname'de gizli ücret yoktur. Jetonlarını ne zaman, neye harcadığını her zaman görürsün; otomatik kesintiler şeffaftır ve istediğin an iptal edebilirsin. Şeffaf faturalandırma bizim en önemli farkımızdır.")
                    .font(.callout)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .padding(.vertical, 4)
            } label: {
                Label("Gizlilik & Şeffaflık", systemImage: "checkmark.shield.fill")
                    .foregroundStyle(Theme.Colors.textPrimary)
            }
            .tint(Theme.Colors.accent)

            HStack {
                Label("Sürüm", systemImage: "info.circle")
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer()
                Text(appVersion)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "theatermasks.fill")
                    .foregroundStyle(Theme.Colors.textTertiary)
                Text("Falname yorumları yapay zekâ ile üretilir ve yalnızca eğlence amaçlıdır. Önemli kararlar için profesyonel destek al.")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
            .padding(.vertical, 2)
        } header: {
            Text("Hakkında")
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .listRowBackground(Theme.Colors.surface)
    }

    // MARK: - Veri

    private func loadProfile() {
        // Bildirim anahtarını sistem durumuna göre yansıt.
        Task {
            await NotificationManager.shared.refreshAuthorizationStatus()
            await MainActor.run { dailyReminderOn = NotificationManager.shared.isAuthorized }
        }

        guard !loaded else { return }
        loaded = true
        guard let p = profile else { return }
        name = p.name
        if let bd = p.birthDate { birthDate = bd }
        if let bt = p.birthTime {
            birthTime = bt
            knowsBirthTime = true
        }
        birthPlace = p.birthPlace
        relationshipStatus = RelationshipStatus(rawValue: p.relationshipStatusRaw) ?? .single
    }

    private func deleteAllReadings() {
        Haptics.shared.medium()
        for reading in allReadings {
            context.delete(reading)
        }
        try? context.save()
    }

    private func persist() {
        guard loaded, let p = profile else { return }
        p.name = name.trimmingCharacters(in: .whitespaces)
        p.birthDate = birthDate
        p.birthTime = knowsBirthTime ? birthTime : nil
        p.birthPlace = birthPlace.trimmingCharacters(in: .whitespaces)
        p.relationshipStatusRaw = relationshipStatus.rawValue
        try? context.save()
    }

    private func restore() {
        Haptics.shared.light()
        isRestoring = true
        Task {
            await store.restore()
            await MainActor.run {
                isRestoring = false
                Haptics.shared.success()
            }
        }
    }
}
