// What the operator can set on a widget: long press → Edit Widget.
// Titles are English keys; ka and ru are in Localizable.strings.

import AppIntents
import SwiftUI
import WidgetKit

enum Metric: String, AppEnum {
  case revenue, orders, averageOrder, pending, lowStock, outOfStock
  case visitors, sessions, conversion, customers, products

  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Metric"
  static let caseDisplayRepresentations: [Metric: DisplayRepresentation] = [
    .revenue: "Revenue",
    .orders: "Orders",
    .averageOrder: "Average order",
    .pending: "To fulfil",
    .lowStock: "Low stock",
    .outOfStock: "Out of stock",
    .visitors: "On the site now",
    .sessions: "Visits",
    .conversion: "Conversion",
    .customers: "Customers",
    .products: "Products",
  ]

  var label: String {
    switch self {
    case .revenue: return t("Revenue")
    case .orders: return t("Orders")
    case .averageOrder: return t("Average order")
    case .pending: return t("To fulfil")
    case .lowStock: return t("Low stock")
    case .outOfStock: return t("Out of stock")
    case .visitors: return t("On the site now")
    case .sessions: return t("Visits")
    case .conversion: return t("Conversion")
    case .customers: return t("Customers")
    case .products: return t("Products")
    }
  }

  /// An image in Assets.xcassets: Lucide, the icon set of the app.
  var icon: String {
    switch self {
    case .revenue: return "banknote"
    case .orders: return "receipt_text"
    case .averageOrder: return "banknote"
    case .pending: return "receipt_text"
    case .lowStock: return "triangle_exclamation_point"
    case .outOfStock: return "shopping_cart"
    case .visitors: return "radio"
    case .sessions: return "users"
    case .conversion: return "percent"
    case .customers: return "user_round"
    case .products: return "package"
    }
  }

  /// The screen a tap opens; see `lib/src/features/shell/app_route.dart`.
  var screen: String {
    switch self {
    case .revenue, .averageOrder, .customers: return "home"
    case .orders: return "orders"
    case .pending: return "pending"
    case .lowStock: return "low-stock"
    case .outOfStock: return "out-of-stock"
    case .visitors, .sessions, .conversion: return "visitors"
    case .products: return "products"
    }
  }

  /// Only what needs attention is coloured, as on the app's Home.
  var tint: Color {
    switch self {
    case .lowStock: return Brand.warning
    case .outOfStock: return Brand.error
    case .visitors: return Brand.success
    default: return Brand.primary
    }
  }

  var isMoney: Bool { self == .revenue || self == .averageOrder }
}

enum Period: String, AppEnum {
  case today, days7, days30, days90

  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Period"
  static let caseDisplayRepresentations: [Period: DisplayRepresentation] = [
    .today: "Today",
    .days7: "7 days",
    .days30: "30 days",
    .days90: "90 days",
  ]

  var label: String {
    switch self {
    case .today: return t("Today")
    case .days7: return t("7 days")
    case .days30: return t("30 days")
    case .days90: return t("90 days")
    }
  }

  /// Today included, as in the app.
  var days: Int {
    switch self {
    case .today: return 1
    case .days7: return 7
    case .days30: return 30
    case .days90: return 90
    }
  }
}

enum ListKind: String, AppEnum {
  case recentOrders, pendingOrders, lowStock, outOfStock, topProducts

  static let typeDisplayRepresentation: TypeDisplayRepresentation = "List"
  static let caseDisplayRepresentations: [ListKind: DisplayRepresentation] = [
    .recentOrders: "Recent orders",
    .pendingOrders: "Orders to fulfil",
    .lowStock: "Low stock",
    .outOfStock: "Out of stock",
    .topProducts: "Top products",
  ]

  var label: String {
    switch self {
    case .recentOrders: return t("Recent orders")
    case .pendingOrders: return t("Orders to fulfil")
    case .lowStock: return t("Low stock")
    case .outOfStock: return t("Out of stock")
    case .topProducts: return t("Top products")
    }
  }

  var icon: String {
    switch self {
    case .recentOrders: return "receipt_text"
    case .pendingOrders: return "receipt_text"
    case .lowStock: return "triangle_exclamation_point"
    case .outOfStock: return "shopping_cart"
    case .topProducts: return "star"
    }
  }

  var screen: String {
    switch self {
    case .recentOrders: return "orders"
    case .pendingOrders: return "pending"
    case .lowStock: return "low-stock"
    case .outOfStock: return "out-of-stock"
    case .topProducts: return "home"
    }
  }
}

enum Shortcut: String, AppEnum {
  case scanner, search, counts, transfers, orders, pending, inventory, products

  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Shortcut"
  static let caseDisplayRepresentations: [Shortcut: DisplayRepresentation] = [
    .scanner: "Scanner",
    .search: "Search",
    .counts: "Stock counts",
    .transfers: "Transfers",
    .orders: "Orders",
    .pending: "To fulfil",
    .inventory: "Inventory",
    .products: "Products",
  ]

  var label: String {
    switch self {
    case .scanner: return t("Scanner")
    case .search: return t("Search")
    case .counts: return t("Stock counts")
    case .transfers: return t("Transfers")
    case .orders: return t("Orders")
    case .pending: return t("To fulfil")
    case .inventory: return t("Inventory")
    case .products: return t("Products")
    }
  }

  var icon: String {
    switch self {
    case .scanner: return "scan_barcode"
    case .search: return "search"
    case .counts: return "clipboard_list"
    case .transfers: return "arrow_left_right"
    case .orders: return "receipt_text"
    case .pending: return "receipt_text"
    case .inventory: return "warehouse"
    case .products: return "package"
    }
  }
}

// MARK: Store

struct StoreEntity: AppEntity {
  let id: String
  let name: String

  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Store"
  static let defaultQuery = StoreQuery()

  var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(title: "\(name)", subtitle: "\(id)")
  }
}

struct StoreQuery: EntityQuery {
  private var names: [String: String] {
    KomeroShared.defaults?.dictionary(forKey: KomeroShared.storeNamesKey) as? [String: String]
      ?? [:]
  }

  func entities(for identifiers: [String]) async throws -> [StoreEntity] {
    let names = self.names
    return identifiers.map { StoreEntity(id: $0, name: names[$0] ?? $0) }
  }

  /// The stores this account can open, as in the app's store picker.
  func suggestedEntities() async throws -> [StoreEntity] {
    guard let api = try? Api(store: nil) else { return [] }

    let rows = (try? await api.get("Tenant", platform: true).json) as? [Json] ?? []
    let stores = rows.compactMap { row -> StoreEntity? in
      let domain = Self.normalize(row.text("domain"))
      let name = row.text("name")
      return domain.isEmpty ? nil : StoreEntity(id: domain, name: name.isEmpty ? domain : name)
    }

    if stores.isEmpty { return [StoreEntity(id: api.store, name: names[api.store] ?? api.store)] }

    KomeroShared.defaults?.set(
      Dictionary(stores.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first }),
      forKey: KomeroShared.storeNamesKey)

    return stores
  }

  /// `https://Wonder.GE/` → `wonder.ge`, as `SessionController` keeps it.
  private static func normalize(_ raw: String) -> String {
    let bare = raw.trimmingCharacters(in: .whitespaces).lowercased()
      .replacingOccurrences(of: "https://", with: "")
      .replacingOccurrences(of: "http://", with: "")
    return bare.split(separator: "/").first.map(String.init) ?? ""
  }
}

// MARK: Configuration intents

struct NumbersConfig: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Store numbers"
  static let description = IntentDescription("Choose the numbers, the period and the store.")

  /// Empty = whichever store is open in the app.
  @Parameter(title: "Store")
  var store: StoreEntity?

  @Parameter(title: "Period", default: .today)
  var period: Period

  @Parameter(title: "First number", default: .revenue)
  var first: Metric

  @Parameter(title: "Second number", default: .orders)
  var second: Metric

  @Parameter(title: "Third number", default: .pending)
  var third: Metric

  @Parameter(title: "Fourth number", default: .lowStock)
  var fourth: Metric

  @Parameter(title: "Show chart", default: true)
  var chart: Bool

  @Parameter(title: "Hide amounts", default: false)
  var hideAmounts: Bool

  var metrics: [Metric] { [first, second, third, fourth] }
}

struct ListConfig: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Store list"
  static let description = IntentDescription("Choose the list and the store.")

  @Parameter(title: "Store")
  var store: StoreEntity?

  @Parameter(title: "List", default: .recentOrders)
  var kind: ListKind

  @Parameter(title: "Hide amounts", default: false)
  var hideAmounts: Bool
}

struct ShortcutsConfig: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Shortcuts"
  static let description = IntentDescription("Choose the buttons.")

  @Parameter(title: "First button", default: .scanner)
  var first: Shortcut

  @Parameter(title: "Second button", default: .search)
  var second: Shortcut

  @Parameter(title: "Third button", default: .counts)
  var third: Shortcut

  @Parameter(title: "Fourth button", default: .orders)
  var fourth: Shortcut

  var shortcuts: [Shortcut] { [first, second, third, fourth] }
}

/// The round arrow on a widget. Running any intent from a widget makes the
/// system ask for a new timeline, so there is nothing to do here.
struct RefreshIntent: AppIntent {
  static let title: LocalizedStringResource = "Refresh"
  static let isDiscoverable = false

  func perform() async throws -> some IntentResult { .result() }
}
