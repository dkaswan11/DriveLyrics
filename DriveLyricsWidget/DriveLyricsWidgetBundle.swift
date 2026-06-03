import SwiftUI
import WidgetKit

@main
struct DriveLyricsWidgetBundle: WidgetBundle {
    var body: some Widget {
        DriveLyricsWidget()
        if #available(iOSApplicationExtension 16.2, *) {
            LyricActivityWidget()
        }
    }
}
