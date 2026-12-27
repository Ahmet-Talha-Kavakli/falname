import ActivityKit
import Foundation

/// Shared between the app (which starts/updates the activity) and the widget
/// extension (which renders it). Added to BOTH targets in project.yml.
struct ReadingActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// 0...1 progress while the reading is being interpreted.
        var progress: Double
        /// Status line, e.g. "Fincanın okunuyor...".
        var status: String
    }

    /// The kind of reading in progress (for the icon/title).
    var readingTitle: String
    var iconName: String
}
