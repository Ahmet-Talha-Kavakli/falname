import SwiftUI
import SwiftData
import StoreKit

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(CreditsManager.self) private var credits
    @Environment(Store.self) private var store

    @State private var purchasingProductID: String? = nil
    @State private var showSuccess: Bool = false
    @State private var purchaseError: String? = nil
    @State private var successScale: CGFloat = 0.6

    private var hasProducts: Bool {
        !store.subscriptionProducts.isEmpty || !store.creditProducts.isEmpty
    }

    private var storeUnavailable: Bool {
        store.loadFailed || !hasProducts
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScrollView {
                    VStack(spacing: Theme.Metrics.spacing) {
                        header

                        if storeUnavailable {
                            unavailableSection
                        } else {
                            if !store.subscriptionProducts.isEmpty {
                                premiumSection
                            }
                            if !store.creditProducts.isEmpty {
                                creditsSection
                            }
                        }

                        restoreButton

                        finePrint
                    }
                    .padding(Theme.Metrics.screenPadding)
                }

                if showSuccess {
                    successOverlay
                }
            }
            .falnameBackground()
            .navigationBarTitleDisplayMode(.inline)
            .alert("Satın alma tamamlanamadı", isPresented: Binding(
                get: { purchaseError != nil },
                set: { if !$0 { purchaseError = nil } }
            )) {
                Button("Tamam", role: .cancel) { purchaseError = nil }
            } message: {
                Text(purchaseError ?? "Bir şeyler ters gitti. Lütfen tekrar dene.")
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Haptics.shared.light()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(Theme.accentGradient)
                .padding(.top, 8)

            Text(store.isPremium ? "Jeton Al" : "Falname Premium")
                .font(Theme.Typeface.serifLargeTitle())
                .foregroundStyle(Theme.Colors.textPrimary)

            Text("Falların seni bekliyor. Şeffaf ve dürüst — gizli ücret yok.")
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Image(systemName: "creditcard")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
                TokenBadge(count: credits.credits)
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 4)
    }

    // MARK: - Premium subscription

    private var premiumSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Premium", icon: "crown")

            VStack(alignment: .leading, spacing: 10) {
                benefitRow(icon: "infinity", text: "Sınırsız fal")
                benefitRow(icon: "hand.raised.slash", text: "Reklamsız deneyim")
                benefitRow(icon: "calendar", text: "Günlük özel içerik")
            }
            .padding(.bottom, 4)

            ForEach(sortedSubscriptions, id: \.id) { product in
                subscriptionCard(product)
            }

            Text("İstediğin an iptal edebilirsin. Gizli ücret yok.")
                .font(.caption)
                .foregroundStyle(Theme.Colors.textTertiary)
                .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private var sortedSubscriptions: [Product] {
        store.subscriptionProducts.sorted { $0.price > $1.price }
    }

    private func isBestValue(_ product: Product) -> Bool {
        // Highest-priced subscription is typically the yearly / best value.
        guard let top = sortedSubscriptions.first else { return false }
        return store.subscriptionProducts.count > 1 && top.id == product.id
    }

    /// Monthly product (shortest period) among the subscriptions, if any.
    private var monthlyProduct: Product? {
        store.subscriptionProducts
            .filter { $0.subscription?.subscriptionPeriod.unit == .month }
            .min { $0.price < $1.price }
    }

    /// Yearly product (year period) among the subscriptions, if any.
    private var yearlyProduct: Product? {
        store.subscriptionProducts
            .first { $0.subscription?.subscriptionPeriod.unit == .year }
    }

    /// Whole-number percentage saved by buying yearly vs 12× monthly.
    private var yearlySavingsPercent: Int? {
        guard let monthly = monthlyProduct, let yearly = yearlyProduct else { return nil }
        let twelveMonths = monthly.price * 12
        guard twelveMonths > 0, yearly.price < twelveMonths else { return nil }
        let saved = (twelveMonths - yearly.price) / twelveMonths
        let percent = NSDecimalNumber(decimal: saved * 100).doubleValue
        let rounded = Int(percent.rounded())
        return rounded > 0 ? rounded : nil
    }

    /// Whether the given product is the yearly plan we can show savings for.
    private func savingsBadge(for product: Product) -> Int? {
        guard let yearly = yearlyProduct, yearly.id == product.id else { return nil }
        return yearlySavingsPercent
    }

    private func subscriptionCard(_ product: Product) -> some View {
        let purchasing = purchasingProductID == product.id
        let best = isBestValue(product)

        return Button {
            purchase(product)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(product.displayName)
                        .font(Theme.Typeface.serifHeadline())
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer()
                    if best {
                        Text("EN AVANTAJLI")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Theme.Colors.base)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Theme.accentGradient, in: Capsule())
                    }
                }

                if !product.description.isEmpty {
                    Text(product.description)
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack {
                    Text(product.displayPrice)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Theme.Colors.accent)
                    if let percent = savingsBadge(for: product) {
                        Text("%\(percent) tasarruf")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.Colors.positive)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Theme.Colors.positive.opacity(0.15), in: Capsule())
                    }
                    Spacer()
                    if purchasing {
                        ProgressView()
                            .tint(Theme.Colors.accent)
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.subheadline)
                            .foregroundStyle(Theme.Colors.textTertiary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(padding: Theme.Metrics.cardPadding)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                    .stroke(best ? Theme.Colors.accent.opacity(0.6) : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .disabled(purchasingProductID != nil)
    }

    // MARK: - Credits

    private var creditsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Jeton Paketleri", icon: "circlebadge.2")

            ForEach(sortedCreditProducts, id: \.id) { product in
                creditCard(product)
            }
        }
    }

    private var sortedCreditProducts: [Product] {
        store.creditProducts.sorted { creditAmount($0) < creditAmount($1) }
    }

    private func creditAmount(_ product: Product) -> Int {
        Store.ProductID.creditGrants[product.id] ?? 0
    }

    private var bestCreditProductID: String? {
        sortedCreditProducts.max { creditAmount($0) < creditAmount($1) }?.id
    }

    private func creditCard(_ product: Product) -> some View {
        let purchasing = purchasingProductID == product.id
        let amount = creditAmount(product)
        let best = product.id == bestCreditProductID && store.creditProducts.count > 1

        return Button {
            purchase(product)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Theme.Colors.surfaceRaised)
                        .frame(width: 52, height: 52)
                    Image(systemName: "sparkle")
                        .font(.system(size: 20, weight: .light))
                        .foregroundStyle(Theme.accentGradient)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("\(amount) Jeton")
                            .font(.headline)
                            .foregroundStyle(Theme.Colors.textPrimary)
                        if best {
                            Text("EN AVANTAJLI")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Theme.Colors.base)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Theme.accentGradient, in: Capsule())
                        }
                    }
                    Text(product.displayName)
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }

                Spacer()

                if purchasing {
                    ProgressView()
                        .tint(Theme.Colors.accent)
                } else {
                    Text(product.displayPrice)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.Colors.accent)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(padding: Theme.Metrics.cardPadding)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Metrics.cornerRadius, style: .continuous)
                    .stroke(best ? Theme.Colors.accent.opacity(0.6) : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .disabled(purchasingProductID != nil)
    }

    // MARK: - Unavailable

    private var unavailableSection: some View {
        VStack(spacing: 16) {
            EmptyStateView(
                icon: "wifi.exclamationmark",
                title: "Mağaza şu an kullanılamıyor",
                message: "Ürünler yüklenemedi. İnternet bağlantını kontrol edip tekrar dene. Bu sırada uygulamayı keşfetmeye devam edebilirsin."
            )

            #if DEBUG
            VStack(spacing: 8) {
                PrimaryButton(title: "Test: 10 jeton ekle", systemImage: "ladybug") {
                    Haptics.shared.success()
                    credits.add(10)
                    dismiss()
                }
                Text("Yalnızca geliştirici test modunda görünür.")
                    .font(.caption2)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
            #endif
        }
        .glassCard(padding: Theme.Metrics.cardPadding)
    }

    // MARK: - Restore

    private var restoreButton: some View {
        GhostButton(title: "Satın alımları geri yükle", systemImage: "arrow.clockwise") {
            Haptics.shared.light()
            Task { await store.restore() }
        }
    }

    // MARK: - Fine print

    private var finePrint: some View {
        VStack(spacing: 8) {
            Text("Falname eğlence amaçlıdır ve profesyonel tavsiye yerine geçmez.")
                .font(.caption2)
                .foregroundStyle(Theme.Colors.textTertiary)
                .multilineTextAlignment(.center)

            Text("Şeffaflık bizim için önemli: ne için ödediğini her zaman açıkça görürsün.")
                .font(.caption2)
                .foregroundStyle(Theme.Colors.textTertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    // MARK: - Success overlay

    private var successOverlay: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 14) {
                ZStack {
                    Image(systemName: "sparkles")
                        .font(.system(size: 86, weight: .light))
                        .foregroundStyle(Theme.Colors.accent.opacity(0.3))
                        .scaleEffect(successScale * 1.3)
                        .opacity(2 - Double(successScale) - 0.4)
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(Theme.Colors.positive)
                        .scaleEffect(successScale)
                }
                Text("Teşekkürler!")
                    .font(Theme.Typeface.serifTitle2())
                    .foregroundStyle(Theme.Colors.textPrimary)
                HStack(spacing: 6) {
                    Image(systemName: "sparkle")
                        .foregroundStyle(Theme.accentGradient)
                    Text("Jetonların güncellendi: \(credits.credits)")
                        .font(.subheadline)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .contentTransition(.numericText())
                        .monospacedDigit()
                }
            }
            .padding(28)
            .glassCard(padding: Theme.Metrics.cardPadding)
            .padding(40)
        }
        .transition(.opacity)
    }

    // MARK: - Helpers

    private func benefitRow(icon: String, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.accent)
                .frame(width: 22)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
    }

    private func purchase(_ product: Product) {
        guard purchasingProductID == nil else { return }
        Haptics.shared.medium()
        purchasingProductID = product.id
        Task {
            let success = await store.purchase(product)
            purchasingProductID = nil
            if success {
                Haptics.shared.success()
                successScale = 0.6
                withAnimation(.smooth) { showSuccess = true }
                withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { successScale = 1 }
                try? await Task.sleep(for: .seconds(1.4))
                dismiss()
            } else {
                Haptics.shared.medium()
                purchaseError = "Satın alma tamamlanamadı. Tekrar denemek istersen buradayız."
            }
        }
    }
}
