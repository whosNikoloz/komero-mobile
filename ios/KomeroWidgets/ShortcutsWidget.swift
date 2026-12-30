import AppIntents
import SwiftUI
import WidgetKit

struct ShortcutsEntry: TimelineEntry {
  let date: Date
  let config: ShortcutsConfig
}

struct ShortcutsProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> ShortcutsEntry {
    ShortcutsEntry(date: .now, config: ShortcutsConfig())
  }

  func snapshot(for configuration: ShortcutsConfig, in context: Context) async
    -> ShortcutsEntry
  {
    ShortcutsEntry(date: .now, config: configuration)
  }

  func timeline(for configuration: ShortcutsConfig, in context: Context) async
    -> Timeline<ShortcutsEntry>
  {
    Timeline(entries: [ShortcutsEntry(date: .now, config: configuration)], policy: .never)
  }
}

struct ShortcutsWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: "KomeroShortcuts", intent: ShortcutsConfig.self, provider: ShortcutsProvider()
    ) { entry in
      ShortcutsView(shortcuts: entry.config.shortcuts)
        .containerBackground(Brand.card, for: .widget)
    }
    .configurationDisplayName("Shortcuts")
    .description("Scanner, search, stock counts and more in one tap.")
    .supportedFamilies([
      .systemSmall, .systemMedium, .systemLarge, .systemExtraLarge,
      .accessoryCircular, .accessoryRectangular, .accessoryInline,
    ])
  }
}

struct ShortcutsView: View {
  @Environment(\.widgetFamily) private var family
  let shortcuts: [Shortcut]

  var body: some View {
    // Only medium and up can hold several links; the rest open the first.
    content.widgetURL(link(shortcuts[0].rawValue, store: nil))
  }

  @ViewBuilder private var content: some View {
    let first = shortcuts[0]

    switch family {
    case .accessoryInline, .accessoryRectangular:
      Text(first.label).font(.komero(16, .semibold))
    case .accessoryCircular:
      ZStack {
        AccessoryWidgetBackground()
        Icon(first.icon, 24)
      }
      .accessibilityLabel(first.label)
    case .systemSmall:
      tile(first, icon: 34)
    case .systemMedium:
      HStack(spacing: 8) { tiles(icon: 24) }
    default:
      LazyVGrid(columns: [GridItem(spacing: 10), GridItem(spacing: 10)], spacing: 10) {
        tiles(icon: 34).frame(minHeight: 140)
      }
    }
  }

  private func tiles(icon: CGFloat) -> some View {
    ForEach(Array(shortcuts.enumerated()), id: \.offset) { _, shortcut in
      Link(destination: link(shortcut.rawValue, store: nil) ?? homeURL) {
        tile(shortcut, icon: icon)
      }
    }
  }

  private func tile(_ shortcut: Shortcut, icon: CGFloat) -> some View {
    VStack(spacing: 8) {
      Icon(shortcut.icon, icon)
        .foregroundStyle(Brand.primary).widgetAccentable()
      Text(shortcut.label)
        .font(.komero(12, .semibold)).foregroundStyle(Brand.text)
        .lineLimit(1).minimumScaleFactor(0.7)
    }
    .padding(6)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Brand.tile, in: RoundedRectangle(cornerRadius: 12))
  }
}
