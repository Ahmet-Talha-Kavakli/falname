import Foundation
import UserNotifications

/// Schedules the daily "ücretsiz falın hazır" reminder — the core retention loop.
/// Warm, on-brand Turkish copy (à la Co–Star's voice) to drive daily return.
@MainActor
final class NotificationManager {
    static let shared = NotificationManager()

    private let center = UNUserNotificationCenter.current()
    private let dailyID = "falname.daily.reminder"

    /// Rotating, opinionated daily reminder lines (kept fresh so they stay tappable).
    private let dailyMessages: [(title: String, body: String)] = [
        ("Fincanın seni bekliyor ☕️", "Bugünün ücretsiz falı hazır. Yıldızlar ne diyor, bir bakalım mı?"),
        ("Bugün içine bir şey doğdu mu? ✨", "Günlük falın hazır. Kahveni koy, gel bakalım."),
        ("Rüyanı unutma 🌙", "Gece gördüklerin bir mesaj olabilir. Tabir için seni bekliyorum."),
        ("Kartlar karıştı 🔮", "Günün tarot kartını çekmeye ne dersin? Ücretsiz falın hazır."),
        ("Yıldızların bugünkü fısıltısı ⭐️", "Burç yorumun seni bekliyor. Bir dakikanı ayır, içine iyi gelsin.")
    ]

    /// Whether notification permission has been determined (cached for UI).
    private(set) var isAuthorized = false

    func requestAuthorization() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            isAuthorized = granted
            if granted { scheduleDailyReminder() }
            return granted
        } catch {
            return false
        }
    }

    func refreshAuthorizationStatus() async {
        let settings = await center.notificationSettings()
        isAuthorized = settings.authorizationStatus == .authorized
    }

    /// Schedule a repeating reminder around 11:00 each day with rotating copy.
    func scheduleDailyReminder(hour: Int = 11, minute: Int = 0) {
        center.removePendingNotificationRequests(withIdentifiers: [dailyID])

        // Pick a message based on day-of-year so it varies but is stable within a day.
        let day = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
        let msg = dailyMessages[day % dailyMessages.count]

        let content = UNMutableNotificationContent()
        content.title = msg.title
        content.body = msg.body
        content.sound = .default

        var date = DateComponents()
        date.hour = hour
        date.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
        let request = UNNotificationRequest(identifier: dailyID, content: content, trigger: trigger)
        center.add(request)
    }

    func cancelDailyReminder() {
        center.removePendingNotificationRequests(withIdentifiers: [dailyID])
    }
}
