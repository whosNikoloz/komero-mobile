import SwiftUI
import WidgetKit

@main
struct KomeroWidgetsBundle: WidgetBundle {
  var body: some Widget {
    NumbersWidget()
    ListWidget()
    ShortcutsWidget()
    KomeroLiveActivity()
    if #available(iOS 18.0, *) {
      ScannerControl()
      SearchControl()
      PendingOrdersControl()
    }
  }
}
