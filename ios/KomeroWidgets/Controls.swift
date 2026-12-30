import AppIntents
import SwiftUI
import WidgetKit

// Buttons for Control Center, the Lock Screen corners and the Action button.
// iOS 18+. The kinds are stored by the system: do not rename them.

@available(iOS 18.0, *)
struct ScannerControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "KomeroScannerControl") {
      ControlWidgetButton(action: OpenKomeroIntent("scanner")) {
        Label(t("Scanner"), systemImage: "barcode.viewfinder")
      }
    }
    .displayName("Scanner")
  }
}

@available(iOS 18.0, *)
struct SearchControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "KomeroSearchControl") {
      ControlWidgetButton(action: OpenKomeroIntent("search")) {
        Label(t("Search"), systemImage: "magnifyingglass")
      }
    }
    .displayName("Search")
  }
}

@available(iOS 18.0, *)
struct PendingOrdersControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "KomeroPendingControl") {
      ControlWidgetButton(action: OpenKomeroIntent("pending")) {
        Label(t("Orders to fulfil"), systemImage: "shippingbox")
      }
    }
    .displayName("Orders to fulfil")
  }
}
