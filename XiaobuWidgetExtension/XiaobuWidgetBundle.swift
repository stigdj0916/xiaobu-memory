import WidgetKit
import SwiftUI

@main
struct XiaobuWidgetBundle: WidgetBundle {
    var body: some Widget {
        XiaobuSuggestionWidget()
        PickupCodeLiveActivity()
    }
}
