import SwiftUI
import SwiftData

@main
struct FalnameApp: App {
    @State private var credits = CreditsManager()
    @State private var store = Store()
    @State private var streak = StreakManager()
    @State private var router = AppRouter()

    let container: ModelContainer = {
        let schema = Schema([Reading.self, UserProfile.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            // Fall back to in-memory so the app still launches if migration fails.
            let mem = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            return try! ModelContainer(for: schema, configurations: [mem])
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootGate()
                .environment(credits)
                .environment(store)
                .environment(streak)
                .environment(router)
                .preferredColorScheme(.dark)
                .tint(Theme.Colors.accent)
                .task {
                    await store.load()
                    // Route StoreKit credit purchases into the wallet.
                    store.onCreditsPurchased = { [credits] amount in credits.add(amount) }
                    await NotificationManager.shared.refreshAuthorizationStatus()
                }
        }
        .modelContainer(container)
    }
}

/// Decides between onboarding and the main app based on the stored profile.
struct RootGate: View {
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]

    var body: some View {
        Group {
            if let profile = profiles.first, profile.hasOnboarded {
                RootView()
            } else {
                OnboardingView(existingProfile: profiles.first)
            }
        }
    }
}
