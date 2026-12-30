import ActivityKit
import SwiftUI
import WidgetKit

/// A stock count in progress or an order on its way: Lock Screen and Dynamic
/// Island. The words come from the app, see `KomeroActivityAttributes`.
struct KomeroLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: KomeroActivityAttributes.self) { context in
      VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 8) {
          Icon(context.attributes.icon, 18).foregroundStyle(Brand.primary)
          Text(context.attributes.title).font(.komero(14, .semibold)).lineLimit(1)
          Spacer(minLength: 4)
          // Nothing updates it while the app is closed, so it says when it was
          // last true.
          Text(context.state.updatedAt, style: .time)
            .font(.komero(12)).foregroundStyle(Brand.muted)
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: 60, alignment: .trailing)
        }
        HStack(alignment: .firstTextBaseline) {
          Text(context.state.headline).font(.komero(20, .bold)).monospacedDigit()
          Spacer(minLength: 4)
          Text(context.state.detail).font(.komero(12)).foregroundStyle(Brand.muted)
        }
        .lineLimit(1)
        ActivityProgress(state: context.state)
      }
      .foregroundStyle(Brand.text)
      .padding(16)
      .activityBackgroundTint(Brand.card)
      .widgetURL(URL(string: context.attributes.url))
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Icon(context.attributes.icon, 24)
            .foregroundStyle(Brand.primary)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text(context.state.headline).font(.komero(16, .bold)).monospacedDigit().lineLimit(1)
        }
        DynamicIslandExpandedRegion(.center) {
          Text(context.attributes.title).font(.komero(14)).lineLimit(1)
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 6) {
            ActivityProgress(state: context.state)
            Text(context.state.detail).font(.komero(12)).foregroundStyle(.secondary).lineLimit(1)
          }
        }
      } compactLeading: {
        Icon(context.attributes.icon, 18).foregroundStyle(Brand.primary)
      } compactTrailing: {
        Text("\(context.state.done)/\(context.state.total)").font(.komero(12)).monospacedDigit()
      } minimal: {
        Icon(context.attributes.icon, 18).foregroundStyle(Brand.primary)
      }
      .widgetURL(URL(string: context.attributes.url))
    }
  }
}

private struct ActivityProgress: View {
  let state: KomeroActivityAttributes.ContentState

  var body: some View {
    ProgressView(value: Double(min(state.done, state.total)), total: Double(max(state.total, 1)))
      .tint(Brand.primary)
      .accessibilityLabel(state.headline)
  }
}

extension KomeroActivityAttributes {
  fileprivate var icon: String { kind == "count" ? "clipboard_list" : "receipt_text" }
}
