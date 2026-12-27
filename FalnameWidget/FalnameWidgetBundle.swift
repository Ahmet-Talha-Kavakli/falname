import WidgetKit
import SwiftUI

@main
struct FalnameWidgetBundle: WidgetBundle {
    var body: some Widget {
        DailyHoroscopeWidget()
        DailyTarotWidget()
        ReadingLiveActivity()
    }
}
