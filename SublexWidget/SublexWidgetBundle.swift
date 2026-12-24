import SwiftUI
import WidgetKit

@main
struct SublexWidgetBundle: WidgetBundle {
    var body: some Widget {
        SublexHomeWidget()
        SublexLockScreenWidget()
        SublexLiveActivity()
    }
}
