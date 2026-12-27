import SwiftUI

enum AppTab: Hashable { case home, coffee, dream, horoscope, tarot, profile }

/// Shared, observable navigation state so any screen can switch the active tab.
@Observable
@MainActor
final class AppRouter {
    var selection: AppTab = .home
}

struct RootView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.selection) {
            Tab("Fallarım", systemImage: "sparkles", value: .home) {
                NavigationStack { HomeView() }
            }
            Tab("Kahve", systemImage: "cup.and.saucer.fill", value: .coffee) {
                NavigationStack { CoffeeView() }
            }
            Tab("Rüya", systemImage: "moon.stars.fill", value: .dream) {
                NavigationStack { DreamView() }
            }
            Tab("Burç", systemImage: "staroflife.fill", value: .horoscope) {
                NavigationStack { HoroscopeView() }
            }
            Tab("Tarot", systemImage: "rectangle.portrait.on.rectangle.portrait.angled.fill", value: .tarot) {
                NavigationStack { TarotView() }
            }
            Tab("Profil", systemImage: "person.crop.circle", value: .profile) {
                NavigationStack { ProfileView() }
            }
        }
        .tint(Theme.Colors.accent)
    }
}
