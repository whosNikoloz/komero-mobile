import AppIntents
import Charts
import SwiftUI
import WidgetKit

struct NumbersEntry: TimelineEntry {
  var date: Date
  var config: NumbersConfig
  /// A metric that is missing could not be read; it shows as a dash.
  var values: [Metric: Double] = [:]
  var days: [Double] = []
  var updated: Date
  var problem: Problem?

  static func sample(_ config: NumbersConfig) -> NumbersEntry {
    NumbersEntry(
      date: .now, config: config,
      values: [
        .revenue: 2480, .orders: 18, .averageOrder: 138, .pending: 5, .lowStock: 7,
        .outOfStock: 2, .visitors: 12, .sessions: 640, .conversion: 2.8,
        .customers: 1240, .products: 386,
      ],
      days: [1200, 1850, 1400, 2300, 1950, 2700, 2480], updated: .now)
  }
}

enum NumbersLoader {
  static func load(_ config: NumbersConfig) async -> NumbersEntry {
    let now = Date()
    var entry = NumbersEntry(date: now, config: config, updated: now)

    do {
      let api = try Api(store: config.store?.id)
      let wanted = Set(config.metrics)
      let today = day(now)
      let from = day(now, back: config.period.days - 1)

      // Never fewer than 30 days: the chart needs a week, and "to fulfil" is
      // counted over the same 30 days the app's Home opens on.
      async let sales = attempt(true) {
        try await api.get(
          "api/statistics/dashboard",
          ["startDate": day(now, back: max(config.period.days, 30) - 1), "endDate": today])
      }
      async let traffic = attempt(
        !wanted.isDisjoint(with: [.visitors, .sessions, .conversion])
      ) {
        try await api.get("api/admin/behavior/overview", ["from": from, "to": today])
      }
      async let totals = attempt(!wanted.isDisjoint(with: [.customers, .products])) {
        try await api.get("api/statistics/summary")
      }

      let answers = await [sales, traffic, totals]
      var oldest = now
      var failure: Error?

      for answer in answers {
        switch answer {
        case .success(let answer)?: oldest = min(oldest, answer.date)
        case .failure(let error)?: failure = failure ?? error
        case nil: break
        }
      }

      if case .success(let answer)? = answers[0], let json = answer.json as? Json {
        readSales(json, from: from, into: &entry)
      }
      if case .success(let answer)? = answers[1], let json = answer.json as? Json {
        let sessions = json.number("sessions")
        entry.values[.visitors] = json.number("activeNow")
        entry.values[.sessions] = sessions
        entry.values[.conversion] =
          sessions == 0 ? 0 : json.number("purchaseSessions") / sessions * 100
      }
      if case .success(let answer)? = answers[2], let json = answer.json as? Json {
        entry.values[.customers] = json.map("totalCustomers").number("value")
        entry.values[.products] = json.map("totalProducts").number("value")
      }

      entry.updated = oldest
      // One closed area is a dash; all of them, or a dead session, is a
      // widget that has to say why it is empty.
      if let failure {
        let problem = Problem(failure)
        if problem == .signedOut || wanted.allSatisfy({ entry.values[$0] == nil }) {
          entry.problem = problem
        }
      }
    } catch {
      entry.problem = Problem(error)
    }

    return entry
  }

  private static func readSales(_ json: Json, from: String, into entry: inout NumbersEntry) {
    let days = json.list("salesOverTime")
      .map { (day: String($0.text("date").prefix(10)), row: $0) }
      .sorted { $0.day < $1.day }
    // Summed from the days: the API's own totals are over the store's life.
    let period = days.filter { $0.day >= from }
    let revenue = period.reduce(0) { $0 + $1.row.number("revenue") }
    let orders = period.reduce(0) { $0 + $1.row.number("orderCount") }

    entry.values[.revenue] = revenue
    entry.values[.orders] = orders
    entry.values[.averageOrder] = orders == 0 ? 0 : revenue / orders
    entry.values[.pending] = json.map("orders").list("statusBreakdown")
      .filter { openStatuses.contains($0.text("status").lowercased()) }
      .reduce(0) { $0 + $1.number("count") }

    let stock = json.map("inventory")
    entry.values[.lowStock] =
      stock["lowStockCount"] == nil
      ? stock.number("lowStockProducts") : stock.number("lowStockCount")
    entry.values[.outOfStock] =
      stock["outOfStockCount"] == nil
      ? stock.number("outOfStockProducts") : stock.number("outOfStockCount")

    // By date, not by position: a day without sales may not be in the answer.
    let revenueByDay = Dictionary(
      days.map { ($0.day, $0.row.number("revenue")) }, uniquingKeysWith: +)
    let shown = max(entry.config.period.days, 7)
    entry.days = (0..<shown).reversed().map { revenueByDay[day(entry.date, back: $0)] ?? 0 }
  }

  private static func attempt(
    _ needed: Bool, _ work: () async throws -> Api.Answer
  ) async -> Result<Api.Answer, Error>? {
    guard needed else { return nil }
    do { return .success(try await work()) } catch { return .failure(error) }
  }
}

let openStatuses: Set<String> = ["pending", "paid", "processing"]

/// `2026-12-30`, in the phone's own time zone like the app sends it.
func day(_ date: Date, back: Int = 0) -> String {
  let calendar = Calendar(identifier: .gregorian)
  let day = calendar.date(byAdding: .day, value: -back, to: date) ?? date
  let parts = calendar.dateComponents([.year, .month, .day], from: day)
  return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
}

struct NumbersProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> NumbersEntry { .sample(NumbersConfig()) }

  func snapshot(for configuration: NumbersConfig, in context: Context) async -> NumbersEntry {
    context.isPreview ? .sample(configuration) : await NumbersLoader.load(configuration)
  }

  func timeline(for configuration: NumbersConfig, in context: Context) async
    -> Timeline<NumbersEntry>
  {
    let entry = await NumbersLoader.load(configuration)
    return Timeline(
      entries: [entry],
      policy: .after(nextRefresh(after: entry.date, failed: entry.problem != nil)))
  }
}

struct NumbersWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: "KomeroNumbers", intent: NumbersConfig.self, provider: NumbersProvider()
    ) { entry in
      NumbersView(entry: entry).containerBackground(Brand.card, for: .widget)
    }
    .configurationDisplayName("Store numbers")
    .description("Revenue, orders, stock and visitors. You choose which.")
    .supportedFamilies([
      .systemSmall, .systemMedium, .systemLarge, .systemExtraLarge,
      .accessoryCircular, .accessoryRectangular, .accessoryInline,
    ])
  }
}

struct NumbersView: View {
  @Environment(\.widgetFamily) private var family
  let entry: NumbersEntry

  private var config: NumbersConfig { entry.config }

  var body: some View {
    Group {
      if let problem = entry.problem { ProblemView(problem: problem) } else { content }
    }
    .widgetURL(link(config.first.screen, store: config.store?.id))
  }

  @ViewBuilder private var content: some View {
    switch family {
    case .accessoryInline:
      Text("\(config.first.label): \(value(config.first))")
        .privacySensitive(config.first.isMoney)
    case .accessoryCircular:
      ZStack {
        AccessoryWidgetBackground()
        VStack(spacing: 1) {
          Icon(config.first.icon, 14)
          number(config.first, 15, .bold)
        }
        .padding(5)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("\(config.first.label): \(value(config.first))")
    case .accessoryRectangular:
      VStack(alignment: .leading, spacing: 1) {
        Text(config.first.label).font(.komero(12)).foregroundStyle(.secondary)
        number(config.first, 20, .bold)
        HStack(spacing: 4) {
          Text(config.second.label).font(.komero(12)).foregroundStyle(.secondary)
          number(config.second, 12, .semibold)
        }
      }
      .lineLimit(1)
      .frame(maxWidth: .infinity, alignment: .leading)
    case .systemSmall:
      VStack(alignment: .leading, spacing: 0) {
        header(showsTime: false)
        Spacer(minLength: 4)
        headline(30)
        Spacer(minLength: 4)
        figure(config.second)
      }
    case .systemMedium:
      VStack(alignment: .leading, spacing: 0) {
        header()
        Spacer(minLength: 6)
        if config.chart {
          HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
              headline(28)
              HStack(alignment: .top, spacing: 14) {
                figure(config.second)
                figure(config.third)
              }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trend.frame(maxWidth: 130)
          }
        } else {
          HStack(alignment: .bottom, spacing: 12) {
            headline(28).frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 0) {
              ForEach(Array(config.metrics.dropFirst().enumerated()), id: \.offset) { index, metric in
                if index > 0 { hairline }
                row(metric, height: 28)
              }
            }
            .frame(maxWidth: .infinity)
          }
        }
      }
    default:
      VStack(alignment: .leading, spacing: 0) {
        header()
        headline(40).padding(.top, 10)
        if config.chart { trend.padding(.vertical, 12) } else { Spacer(minLength: 8) }
        ForEach(Array(config.metrics.dropFirst().enumerated()), id: \.offset) { index, metric in
          if index > 0 { hairline }
          Link(destination: link(metric.screen, store: config.store?.id) ?? homeURL) {
            row(metric, height: 40)
          }
        }
      }
    }
  }

  private func header(showsTime: Bool = true) -> some View {
    WidgetHeader(
      title: config.period.label, subtitle: config.store?.name, updated: entry.updated,
      showsTime: showsTime)
  }

  /// The one big number, as at the top of the app's Home.
  private func headline(_ size: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      number(config.first, size, .bold).tracking(size * -0.03).widgetAccentable()
      Text(config.first.label).font(.komero(12)).foregroundStyle(Brand.muted).lineLimit(1)
    }
  }

  private func figure(_ metric: Metric) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      number(metric, 17, .semibold)
      Text(metric.label).font(.komero(11)).foregroundStyle(Brand.muted).lineLimit(1)
    }
  }

  private func row(_ metric: Metric, height: CGFloat) -> some View {
    HStack(spacing: 8) {
      Icon(metric.icon, 16).foregroundStyle(metric.tint)
      Text(metric.label).font(.komero(13)).foregroundStyle(Brand.text).lineLimit(1)
      Spacer(minLength: 4)
      number(metric, 14, .semibold).layoutPriority(1)
    }
    .frame(minHeight: height)
  }

  /// The app's own trend: a line, and its colour fading out underneath.
  /// It is always revenue; beside another number it has to say so.
  private var trend: some View {
    VStack(alignment: .trailing, spacing: 4) {
      if config.first != .revenue {
        Text(Metric.revenue.label).font(.komero(11)).foregroundStyle(Brand.muted).lineLimit(1)
      }
      trendLine
    }
    // No figures on it, but it is still the store's takings.
    .opacity(config.hideAmounts ? 0 : 1)
  }

  private var trendLine: some View {
    Chart(Array(entry.days.enumerated()), id: \.offset) { day in
      AreaMark(x: .value("Day", day.offset), y: .value("Revenue", day.element))
        .foregroundStyle(
          LinearGradient(
            colors: [Brand.primary.opacity(0.16), Brand.primary.opacity(0)],
            startPoint: .top, endPoint: .bottom))
        .interpolationMethod(.monotone)
      LineMark(x: .value("Day", day.offset), y: .value("Revenue", day.element))
        .foregroundStyle(Brand.primary)
        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        .interpolationMethod(.monotone)
    }
    .chartXScale(domain: 0...max(entry.days.count - 1, 1))
    .chartXAxis(.hidden)
    .chartYAxis(.hidden)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .widgetAccentable()
    .privacySensitive()
    .accessibilityLabel(t("Sales by day"))
  }

  private func number(_ metric: Metric, _ size: CGFloat, _ weight: KomeroWeight) -> some View {
    Text(value(metric))
      .font(.komero(size, weight))
      .monospacedDigit()
      .lineLimit(1)
      .minimumScaleFactor(0.5)
      .privacySensitive(metric.isMoney)
  }

  private func value(_ metric: Metric) -> String {
    guard let value = entry.values[metric] else { return "—" }
    if metric.isMoney {
      return config.hideAmounts ? hiddenAmount : money(value, compact: family.isTight)
    }
    if metric == .conversion {
      return value.formatted(.number.precision(.fractionLength(0...1))) + "%"
    }
    return count(value, compact: family.isTight)
  }
}

extension WidgetFamily {
  /// Room for a handful of characters only.
  var isTight: Bool { self == .accessoryCircular || self == .accessoryInline }
}
