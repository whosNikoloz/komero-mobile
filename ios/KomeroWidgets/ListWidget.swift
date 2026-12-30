import AppIntents
import SwiftUI
import WidgetKit

struct ListRow: Identifiable {
  enum Tone { case normal, good, warning, bad }

  let id: String
  let title: String
  var subtitle = ""
  let trailing: String
  var isMoney = false
  var tone = Tone.normal
  let screen: String
}

struct ListEntry: TimelineEntry {
  var date: Date
  var config: ListConfig
  var rows: [ListRow] = []
  /// All there are, when that is known; the widget shows only the first few.
  var total: Int?
  var updated: Date
  var problem: Problem?

  static func sample(_ config: ListConfig) -> ListEntry {
    let stock = config.kind == .lowStock || config.kind == .outOfStock
    let names =
      stock || config.kind == .topProducts
      ? ["Linen shirt", "Leather belt", "Canvas bag", "Wool scarf"]
      : ["Nino B.", "Giorgi K.", "Ana M.", "Luka T."]
    return ListEntry(
      date: .now, config: config,
      rows: names.enumerated().map { index, name in
        ListRow(
          id: "\(index)", title: name,
          trailing: stock ? "\(index + 1)" : money(Double(149 - index * 20)),
          isMoney: !stock, screen: config.kind.screen)
      },
      total: names.count, updated: .now)
  }
}

enum ListLoader {
  static func load(_ config: ListConfig) async -> ListEntry {
    let now = Date()
    var entry = ListEntry(date: now, config: config, updated: now)

    do {
      let api = try Api(store: config.store?.id)
      let answer: Api.Answer

      switch config.kind {
      case .recentOrders, .pendingOrders:
        // The endpoint cannot filter by status, so open orders are picked out
        // of the newest 50, as the app's own list does with what it loaded.
        let pending = config.kind == .pendingOrders
        answer = try await api.get(
          "Order/get-all-orders", ["page": "1", "pageSize": pending ? "50" : "10"])
        let json = answer.json as? Json ?? [:]
        let all = json["items"] == nil ? json.list("data") : json.list("items")
        let orders = pending ? all.filter { openStatuses.contains(status($0)) } : all
        entry.rows = orders.map(order)
        entry.total = pending ? orders.count : nil

      case .lowStock:
        let limit = max(KomeroShared.defaults?.integer(forKey: KomeroShared.lowStockKey) ?? 5, 1)
        answer = try await api.get("Stock/low-stock/\(limit)")
        let stock = (answer.json as? [Json] ?? [])
          .filter { $0.number("availableQuantity") > 0 }
          .sorted { $0.number("availableQuantity") < $1.number("availableQuantity") }
        entry.rows = stock.map { product($0, .warning) }
        entry.total = stock.count

      case .outOfStock:
        answer = try await api.get("Stock/out-of-stock")
        let stock = answer.json as? [Json] ?? []
        entry.rows = stock.map { product($0, .bad) }
        entry.total = stock.count

      case .topProducts:
        answer = try await api.get(
          "api/statistics/dashboard", ["startDate": day(now, back: 29), "endDate": day(now)])
        entry.rows = (answer.json as? Json ?? [:]).list("topSellingProducts").map {
          ListRow(
            id: $0.text("productId"), title: $0.text("productName"),
            subtitle: "\(count($0.number("totalUnitsSold"))) \(t("sold"))",
            trailing: money($0.number("totalRevenue")), isMoney: true, screen: "home")
        }
      }

      entry.updated = answer.date
      // More than any size can show; a timeline entry is kept in memory.
      entry.rows = Array(entry.rows.prefix(12))
    } catch {
      entry.problem = Problem(error)
    }

    return entry
  }

  private static let statuses = [
    "pending", "paid", "processing", "shipped", "delivered", "cancelled", "refunded",
  ]

  /// The wire carries the number or the name (see `OrderStatus.fromWire`).
  private static func status(_ order: Json) -> String {
    let raw = order.text("status").lowercased()
    guard let index = Int(raw) else { return raw }
    return statuses.indices.contains(index) ? statuses[index] : "pending"
  }

  private static func order(_ json: Json) -> ListRow {
    let status = status(json)
    let customer = json.text("customerName")
    let tone: ListRow.Tone
    switch status {
    case "delivered", "paid": tone = .good
    case "pending": tone = .warning
    case "cancelled", "refunded": tone = .bad
    default: tone = .normal
    }
    return ListRow(
      id: json.text("id"), title: customer.isEmpty ? t("Guest") : customer,
      subtitle: t("status.\(status)"), trailing: money(json.number("total")), isMoney: true,
      tone: tone, screen: "order/\(json.text("id"))")
  }

  private static func product(_ json: Json, _ tone: ListRow.Tone) -> ListRow {
    ListRow(
      // One product can have a row per branch.
      id: json.text("id") + json.text("locationId"), title: json.text("productName"),
      subtitle: json.text("locationName"), trailing: count(json.number("availableQuantity")),
      tone: tone, screen: tone == .bad ? "out-of-stock" : "low-stock")
  }
}

struct ListProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> ListEntry { .sample(ListConfig()) }

  func snapshot(for configuration: ListConfig, in context: Context) async -> ListEntry {
    context.isPreview ? .sample(configuration) : await ListLoader.load(configuration)
  }

  func timeline(for configuration: ListConfig, in context: Context) async
    -> Timeline<ListEntry>
  {
    let entry = await ListLoader.load(configuration)
    return Timeline(
      entries: [entry],
      policy: .after(nextRefresh(after: entry.date, failed: entry.problem != nil)))
  }
}

struct ListWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: "KomeroList", intent: ListConfig.self, provider: ListProvider()) {
      entry in
      ListView(entry: entry).containerBackground(Brand.card, for: .widget)
    }
    .configurationDisplayName("Store list")
    .description("Recent orders, orders to fulfil, stock running out or top products.")
    .supportedFamilies([
      .systemSmall, .systemMedium, .systemLarge, .systemExtraLarge,
      .accessoryCircular, .accessoryRectangular, .accessoryInline,
    ])
  }
}

struct ListView: View {
  @Environment(\.widgetFamily) private var family
  let entry: ListEntry

  private var kind: ListKind { entry.config.kind }
  private var total: String { entry.total.map { count(Double($0)) } ?? "\(entry.rows.count)" }

  var body: some View {
    Group {
      if let problem = entry.problem { ProblemView(problem: problem) } else { content }
    }
    .widgetURL(link(kind.screen, store: entry.config.store?.id))
  }

  @ViewBuilder private var content: some View {
    switch family {
    case .accessoryInline:
      if let total = entry.total {
        Text("\(kind.label): \(total)")
      } else {
        Text(entry.rows.first?.title ?? t("Nothing here"))
          .privacySensitive()
      }
    case .accessoryCircular:
      ZStack {
        AccessoryWidgetBackground()
        VStack(spacing: 0) {
          Icon(kind.icon, entry.total == nil ? 22 : 14)
          // Recent orders and top products have no meaningful count.
          if entry.total != nil {
            Text(total).font(.komero(15, .bold)).monospacedDigit().minimumScaleFactor(0.5)
          }
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(entry.total == nil ? kind.label : "\(kind.label): \(total)")
    case .accessoryRectangular:
      VStack(alignment: .leading, spacing: 1) {
        Text(kind.label).font(.komero(12, .semibold)).foregroundStyle(.secondary)
        ForEach(entry.rows.prefix(2)) { row in
          HStack(spacing: 4) {
            Text(row.title).lineLimit(1)
            Spacer(minLength: 2)
            Text(amount(row)).monospacedDigit()
          }
          .font(.komero(13))
          .privacySensitive()
        }
        if entry.rows.isEmpty { Text(t("Nothing here")).font(.komero(13)) }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    default:
      VStack(alignment: .leading, spacing: 0) {
        WidgetHeader(
          title: entry.total == nil ? kind.label : "\(kind.label) · \(total)",
          subtitle: entry.config.store?.name, updated: entry.updated,
          showsTime: family != .systemSmall)
        if entry.rows.isEmpty {
          Text(t("Nothing here"))
            .font(.komero(13)).foregroundStyle(Brand.muted)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
          ForEach(Array(entry.rows.prefix(limit).enumerated()), id: \.offset) { index, row in
            if index > 0 { hairline }
            Link(destination: link(row.screen, store: entry.config.store?.id) ?? homeURL) {
              line(row).frame(maxHeight: 44)
            }
          }
          Spacer(minLength: 0)
        }
      }
    }
  }

  private var limit: Int {
    family == .systemSmall || family == .systemMedium ? 3 : 8
  }

  private func line(_ row: ListRow) -> some View {
    HStack(spacing: 8) {
      if family != .systemSmall {
        Circle().fill(color(row.tone)).frame(width: 7, height: 7).accessibilityHidden(true)
      }
      VStack(alignment: .leading, spacing: 0) {
        Text(row.title).font(.komero(13)).foregroundStyle(Brand.text)
        if family != .systemSmall, !row.subtitle.isEmpty {
          Text(row.subtitle).font(.komero(11)).foregroundStyle(Brand.muted)
        }
      }
      .lineLimit(1)
      Spacer(minLength: 4)
      Text(amount(row))
        .font(.komero(13, .semibold)).monospacedDigit()
        .foregroundStyle(Brand.text)
        .lineLimit(1)
        .layoutPriority(1)
    }
    // Customer names as much as amounts.
    .privacySensitive()
  }

  private func amount(_ row: ListRow) -> String {
    row.isMoney && entry.config.hideAmounts ? hiddenAmount : row.trailing
  }

  private func color(_ tone: ListRow.Tone) -> Color {
    switch tone {
    case .normal: return Brand.primary
    case .good: return Brand.success
    case .warning: return Brand.warning
    case .bad: return Brand.error
    }
  }
}
