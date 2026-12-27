import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Configuration intent (pick your sign)

struct HoroscopeConfigIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Burç Seç"
    static let description = IntentDescription("Günlük burç yorumu için burcunu seç.")

    @Parameter(title: "Burç", default: .leo)
    var sign: WidgetZodiac
}

enum WidgetZodiac: String, AppEnum {
    case aries, taurus, gemini, cancer, leo, virgo
    case libra, scorpio, sagittarius, capricorn, aquarius, pisces

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Burç")
    static let caseDisplayRepresentations: [WidgetZodiac: DisplayRepresentation] = [
        .aries: "Koç", .taurus: "Boğa", .gemini: "İkizler", .cancer: "Yengeç",
        .leo: "Aslan", .virgo: "Başak", .libra: "Terazi", .scorpio: "Akrep",
        .sagittarius: "Yay", .capricorn: "Oğlak", .aquarius: "Kova", .pisces: "Balık"
    ]

    var index: Int { WidgetZodiac.allCases.firstIndex(of: self) ?? 4 }
    var tr: String { WidgetHoroscope.signs[index].tr }
    var symbol: String { WidgetHoroscope.signs[index].symbol }
}

// MARK: - Timeline

struct HoroscopeEntry: TimelineEntry {
    let date: Date
    let sign: WidgetZodiac
    let message: String
}

struct HoroscopeProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> HoroscopeEntry {
        HoroscopeEntry(date: .now, sign: .leo, message: WidgetHoroscope.messages[0])
    }

    func snapshot(for configuration: HoroscopeConfigIntent, in context: Context) async -> HoroscopeEntry {
        HoroscopeEntry(date: .now, sign: configuration.sign, message: WidgetHoroscope.message(for: .now))
    }

    func timeline(for configuration: HoroscopeConfigIntent, in context: Context) async -> Timeline<HoroscopeEntry> {
        let entry = HoroscopeEntry(date: .now, sign: configuration.sign, message: WidgetHoroscope.message(for: .now))
        // Refresh at the next midnight.
        let next = Calendar.current.nextDate(after: .now, matching: DateComponents(hour: 0, minute: 1), matchingPolicy: .nextTime) ?? .now.addingTimeInterval(3600)
        return Timeline(entries: [entry], policy: .after(next))
    }
}

// MARK: - View

struct DailyHoroscopeWidgetView: View {
    var entry: HoroscopeEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: entry.sign.symbol)
                    .foregroundStyle(WidgetTheme.accent)
                Text(entry.sign.tr)
                    .font(.system(.headline, design: .serif))
                    .foregroundStyle(WidgetTheme.textPrimary)
                Spacer()
            }
            Text("Günün Burcu")
                .font(.caption2)
                .foregroundStyle(WidgetTheme.textSecondary)
            Spacer(minLength: 2)
            Text(entry.message)
                .font(.footnote)
                .foregroundStyle(WidgetTheme.textPrimary)
                .lineLimit(3)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(for: .widget) {
            LinearGradient(colors: [WidgetTheme.surface, WidgetTheme.base],
                           startPoint: .top, endPoint: .bottom)
        }
    }
}

struct DailyHoroscopeWidget: Widget {
    let kind = "DailyHoroscopeWidget"
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: HoroscopeConfigIntent.self, provider: HoroscopeProvider()) { entry in
            DailyHoroscopeWidgetView(entry: entry)
        }
        .configurationDisplayName("Günlük Burç")
        .description("Burcunun günlük mesajı.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
