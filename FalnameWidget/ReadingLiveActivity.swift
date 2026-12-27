import ActivityKit
import WidgetKit
import SwiftUI

/// Live Activity shown while a reading is being interpreted (Lock Screen + Dynamic Island).
struct ReadingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ReadingActivityAttributes.self) { context in
            // Lock Screen / banner
            HStack(spacing: 12) {
                Image(systemName: context.attributes.iconName)
                    .font(.title2)
                    .foregroundStyle(WidgetTheme.accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text(context.attributes.readingTitle)
                        .font(.system(.headline, design: .serif))
                        .foregroundStyle(WidgetTheme.textPrimary)
                    Text(context.state.status)
                        .font(.caption)
                        .foregroundStyle(WidgetTheme.textSecondary)
                    ProgressView(value: context.state.progress)
                        .tint(WidgetTheme.accent)
                }
                Spacer()
            }
            .padding()
            .activityBackgroundTint(WidgetTheme.base)
            .activitySystemActionForegroundColor(WidgetTheme.accent)

        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: context.attributes.iconName)
                        .foregroundStyle(WidgetTheme.accent)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.readingTitle)
                        .font(.system(.subheadline, design: .serif))
                        .foregroundStyle(WidgetTheme.textPrimary)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 4) {
                        Text(context.state.status)
                            .font(.caption2)
                            .foregroundStyle(WidgetTheme.textSecondary)
                        ProgressView(value: context.state.progress)
                            .tint(WidgetTheme.accent)
                    }
                }
            } compactLeading: {
                Image(systemName: context.attributes.iconName)
                    .foregroundStyle(WidgetTheme.accent)
            } compactTrailing: {
                ProgressView(value: context.state.progress)
                    .progressViewStyle(.circular)
                    .tint(WidgetTheme.accent)
            } minimal: {
                Image(systemName: context.attributes.iconName)
                    .foregroundStyle(WidgetTheme.accent)
            }
            .widgetURL(URL(string: "falname://reading"))
            .keylineTint(WidgetTheme.accent)
        }
    }
}
