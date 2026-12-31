import AppIntents
import Charts
import SwiftUI
import WidgetKit

/// The slots of `lib/src/core/theme/tokens.dart` the widgets use.
enum Brand {
  static let primary = pair(0x2D4EC4, 0x0A84FF)
  static let card = pair(0xFFFFFF, 0x1C1C1E)
  static let tile = pair(0xF0F4FF, 0x2C2C2E)
  static let border = pair(0xE2E8F0, 0x2C2C2E)
  static let text = pair(0x020617, 0xFFFFFF)
  static let muted = pair(0x64748B, 0x8E8E93)
  static let success = pair(0x059669, 0x30D158)
  static let warning = pair(0xD97706, 0xFF9F0A)
  static let error = pair(0xDC2626, 0xFF453A)

  private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(UIColor { $0.userInterfaceStyle == .dark ? color(dark) : color(light) })
  }

  private static func color(_ hex: UInt32) -> UIColor {
    UIColor(
      red: CGFloat((hex >> 16) & 0xFF) / 255,
      green: CGFloat((hex >> 8) & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255,
      alpha: 1)
  }
}

// MARK: Type and icons

enum KomeroWeight: String {
  case medium = "Medium"
  case semibold = "SemiBold"
  case bold = "Bold"
}

extension Font {
  /// Inter, and FiraGO for Georgian, which Inter does not have: the app's own
  /// pair. Follows the phone's text size up to the app's own limit.
  static func komero(_ size: CGFloat, _ weight: KomeroWeight = .medium) -> Font {
    let scaled = min(UIFontMetrics.default.scaledValue(for: size), size * 1.3)
    let georgian = UIFontDescriptor(name: "FiraGO-\(weight.rawValue)", size: scaled)
    let descriptor = UIFontDescriptor(name: "Inter-\(weight.rawValue)", size: scaled)
      .addingAttributes([.cascadeList: [georgian]])
    return Font(UIFont(descriptor: descriptor, size: scaled))
  }
}

struct Icon: View {
  let name: String
  let size: CGFloat

  init(_ name: String, _ size: CGFloat) {
    self.name = name
    self.size = size
  }

  var body: some View {
    Image(name).renderingMode(.template).resizable().scaledToFit()
      .frame(width: size, height: size)
      .accessibilityHidden(true)
  }
}

let homeURL = URL(string: "komero://open/home")!

var hairline: some View { Rectangle().fill(Brand.border).frame(height: 1) }

// MARK: Language

/// The language picked in the app, which can differ from the phone's.
private var languageCode: String {
  let picked = KomeroShared.defaults?.string(forKey: KomeroShared.localeKey)
  let device = Locale.preferredLanguages.first.map { String($0.prefix(2)) }
  let code = picked ?? device ?? "en"
  return ["en", "ka", "ru"].contains(code) ? code : "en"
}

/// English is the key, so a missing translation reads as English.
func t(_ key: String) -> String {
  guard let path = Bundle.main.path(forResource: languageCode, ofType: "lproj"),
    let bundle = Bundle(path: path)
  else { return key }

  return bundle.localizedString(forKey: key, value: key, table: nil)
}

// MARK: Numbers

func count(_ value: Double, compact: Bool = false) -> String {
  let locale = Locale(identifier: languageCode)
  return compact && value >= 10_000
    ? value.formatted(
      .number.notation(.compactName).precision(.fractionLength(0...1)).locale(locale))
    : value.formatted(.number.precision(.fractionLength(0)).locale(locale))
}

// ponytail: always ₾, as on the app's Home; statistics carry no currency.
func money(_ value: Double, compact: Bool = false) -> String {
  let locale = Locale(identifier: languageCode)
  let digits = value.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 2
  let number =
    compact && value >= 10_000
    ? count(value, compact: true)
    : value.formatted(.number.precision(.fractionLength(digits)).locale(locale))
  return languageCode == "en" ? "₾\(number)" : "\(number) ₾"
}

let hiddenAmount = "••••"

func link(_ screen: String, store: String?) -> URL? {
  var parts = URLComponents()
  parts.scheme = "komero"
  parts.host = "open"
  parts.path = "/" + screen
  if let store { parts.queryItems = [URLQueryItem(name: "store", value: store)] }
  return parts.url
}

// MARK: Shared pieces

/// Why there is nothing to show.
enum Problem {
  case signedOut, denied, unreachable

  init(_ error: Error) {
    switch error as? Api.Failure {
    case .signedOut: self = .signedOut
    case .denied: self = .denied
    default: self = .unreachable
    }
  }

  var text: String {
    switch self {
    case .signedOut: return t("Sign in to your store")
    case .denied: return t("You do not have access")
    case .unreachable: return t("No connection")
    }
  }

  var icon: String {
    switch self {
    case .signedOut: return "user_round"
    case .denied: return "lock"
    case .unreachable: return "wifi_off"
    }
  }
}

struct ProblemView: View {
  @Environment(\.widgetFamily) private var family
  let problem: Problem

  var body: some View {
    switch family {
    case .accessoryInline, .accessoryRectangular:
      Text(problem.text).font(.komero(13))
    case .accessoryCircular:
      ZStack {
        AccessoryWidgetBackground()
        Icon(problem.icon, 20)
      }
      .accessibilityLabel(problem.text)
    default:
      full
    }
  }

  private var isSmall: Bool { family == .systemSmall }

  private var full: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .top, spacing: 14) {
        badge
        if problem == .signedOut { hint } else { Spacer(minLength: 0) }
      }
      .frame(maxHeight: .infinity, alignment: .top)

      Text(problem.text)
        .font(.komero(isSmall ? 15 : 18, .bold)).foregroundStyle(Brand.text)
        .lineLimit(2).minimumScaleFactor(0.8)
        .padding(.top, 6)
      if problem == .signedOut, !isSmall {
        Text(t("Orders, stock and sales at a glance"))
          .font(.komero(12)).foregroundStyle(Brand.muted).lineLimit(1)
          .padding(.top, 2)
      }
      action.padding(.top, 10)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }

  @ViewBuilder private var badge: some View {
    if problem == .signedOut {
      Image("komero_mark").resizable().scaledToFit()
        .frame(width: 34, height: 34)
        .clipShape(Circle())
        .accessibilityHidden(true)
    } else {
      Icon(problem.icon, 17).foregroundStyle(Brand.primary)
        .frame(width: 34, height: 34)
        .background(Brand.tile, in: Circle())
    }
  }

  /// Signing in is a tap anywhere: the widget's own link opens the app.
  @ViewBuilder private var action: some View {
    switch problem {
    case .signedOut:
      pill(t("Sign in"))
    case .unreachable:
      Button(intent: RefreshIntent()) { pill(t("Refresh")) }.buttonStyle(.plain)
    case .denied:
      EmptyView()
    }
  }

  private func pill(_ label: String) -> some View {
    Text(label).font(.komero(13, .semibold)).foregroundStyle(.white).lineLimit(1)
      .padding(.horizontal, 16).padding(.vertical, 8)
      .background(Brand.primary, in: RoundedRectangle(cornerRadius: 10))
  }

  /// Not a figure of anyone's store: a hint of what will be here.
  private var hint: some View {
    let days: [Double] = [3, 5, 4, 7, 6, 8.5, 10]
    return Chart(Array(days.enumerated()), id: \.offset) { day in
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
    .chartXScale(domain: 0...(days.count - 1))
    .chartXAxis(.hidden)
    .chartYAxis(.hidden)
    .opacity(0.45)
    .accessibilityHidden(true)
  }
}

/// Title on the left; the time of the numbers and the refresh button on the
/// right. The time is what tells a number from an hour ago from one of now.
struct WidgetHeader: View {
  let title: String
  let subtitle: String?
  let updated: Date
  var showsTime = true

  var body: some View {
    HStack(spacing: 6) {
      Text([title, subtitle].compactMap { $0 }.joined(separator: " · "))
        .font(.komero(13, .semibold)).foregroundStyle(Brand.muted).lineLimit(1)
      Spacer(minLength: 0)
      if showsTime {
        Text(updated, style: .time).font(.komero(11)).foregroundStyle(Brand.muted)
      }
      Button(intent: RefreshIntent()) {
        Icon("refresh_cw", 14)
          .foregroundStyle(Brand.primary)
          .padding(4)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(t("Refresh"))
    }
  }
}

/// Half-hourly, and just after midnight, when "today" starts over.
func nextRefresh(after now: Date, failed: Bool) -> Date {
  let soon = now.addingTimeInterval(failed ? 10 * 60 : 30 * 60)
  let midnight = Calendar.current.startOfDay(for: now).addingTimeInterval(86_400 + 60)
  return min(soon, midnight)
}
