import WidgetKit
import SwiftUI

struct TarotEntry: TimelineEntry {
    let date: Date
    let name: String
    let symbol: String
    let message: String
}

struct TarotProvider: TimelineProvider {
    func placeholder(in context: Context) -> TarotEntry {
        let c = WidgetTarot.cards[0]
        return TarotEntry(date: .now, name: c.name, symbol: c.symbol, message: c.message)
    }

    func getSnapshot(in context: Context, completion: @escaping (TarotEntry) -> Void) {
        let c = WidgetTarot.card(for: .now)
        completion(TarotEntry(date: .now, name: c.name, symbol: c.symbol, message: c.message))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TarotEntry>) -> Void) {
        let c = WidgetTarot.card(for: .now)
        let entry = TarotEntry(date: .now, name: c.name, symbol: c.symbol, message: c.message)
        let next = Calendar.current.nextDate(after: .now, matching: DateComponents(hour: 0, minute: 1), matchingPolicy: .nextTime) ?? .now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct DailyTarotWidgetView: View {
    var entry: TarotEntry

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: entry.symbol)
                .font(.title2)
                .foregroundStyle(WidgetTheme.accent)
            Text(entry.name)
                .font(.system(.headline, design: .serif))
                .foregroundStyle(WidgetTheme.textPrimary)
                .multilineTextAlignment(.center)
            Text(entry.message)
                .font(.caption2)
                .foregroundStyle(WidgetTheme.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .containerBackground(for: .widget) {
            LinearGradient(colors: [WidgetTheme.surface, WidgetTheme.base],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

struct DailyTarotWidget: Widget {
    let kind = "DailyTarotWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TarotProvider()) { entry in
            DailyTarotWidgetView(entry: entry)
        }
        .configurationDisplayName("Günün Tarot Kartı")
        .description("Her gün yeni bir tarot kartı çek.")
        .supportedFamilies([.systemSmall])
    }
}
