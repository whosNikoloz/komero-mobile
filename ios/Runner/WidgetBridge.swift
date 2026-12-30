import ActivityKit
import Flutter
import Foundation
import WidgetKit

/// The native end of `lib/src/core/home_widgets.dart`.
final class WidgetBridge {
  private let channel: FlutterMethodChannel
  private var observer: NSObjectProtocol?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "komero/widgets", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
    observer = NotificationCenter.default.addObserver(
      forName: KomeroShared.routeNotification, object: nil, queue: .main
    ) { [weak self] _ in
      self?.channel.invokeMethod("routeReady", arguments: nil)
    }
  }

  deinit {
    if let observer { NotificationCenter.default.removeObserver(observer) }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]

    switch call.method {
    case "sync":
      sync(args)
      result(nil)
    case "clear":
      clear()
      result(nil)
    case "reload":
      WidgetCenter.shared.reloadAllTimelines()
      result(nil)
    case "takeRoute":
      let route = KomeroShared.defaults?.string(forKey: KomeroShared.routeKey)
      KomeroShared.defaults?.removeObject(forKey: KomeroShared.routeKey)
      result(route)
    case "liveSupported", "liveStart", "liveUpdate", "liveEnd", "liveIds":
      // The extension that draws them is iOS 17+, so an older phone would
      // start an activity nothing can show.
      if #available(iOS 17.0, *) {
        live(call.method, args, result)
      } else {
        result(call.method == "liveIds" ? [String]() : false)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func sync(_ args: [String: Any]) {
    guard let token = args["token"] as? String,
      let domain = args["domain"] as? String,
      let api = args["api"] as? String
    else { return }

    let next = KomeroShared.Session(token: token, domain: domain, api: api)

    if let current = KomeroShared.loadSession(), current.token != token {
      // Another operator: nothing the last one saw may stay on the screen.
      clearCache()
    }

    KomeroShared.saveSession(next)

    let defaults = KomeroShared.defaults
    if let locale = args["locale"] as? String {
      defaults?.set(locale, forKey: KomeroShared.localeKey)
    } else {
      defaults?.removeObject(forKey: KomeroShared.localeKey)
    }
    defaults?.set(args["lowStock"] as? Int ?? 5, forKey: KomeroShared.lowStockKey)

    WidgetCenter.shared.reloadAllTimelines()
  }

  private func clear() {
    KomeroShared.saveSession(nil)
    KomeroShared.defaults?.removeObject(forKey: KomeroShared.storeNamesKey)
    clearCache()
    WidgetCenter.shared.reloadAllTimelines()

    if #available(iOS 16.2, *) {
      Task {
        for activity in Activity<KomeroActivityAttributes>.activities {
          await activity.end(nil, dismissalPolicy: .immediate)
        }
      }
    }
  }

  private func clearCache() {
    if let directory = KomeroShared.cacheDirectory {
      try? FileManager.default.removeItem(at: directory)
    }
  }

  // MARK: Live activities

  @available(iOS 16.2, *)
  private func live(
    _ method: String, _ args: [String: Any], _ result: @escaping FlutterResult
  ) {
    let id = args["id"] as? String ?? ""
    let running = Activity<KomeroActivityAttributes>.activities.filter {
      $0.activityState == .active || $0.activityState == .stale
    }
    let mine = running.filter { $0.attributes.id == id }
    let state = KomeroActivityAttributes.ContentState(
      headline: args["headline"] as? String ?? "",
      detail: args["detail"] as? String ?? "",
      done: args["done"] as? Int ?? 0,
      total: args["total"] as? Int ?? 0,
      updatedAt: Date()
    )
    let content = ActivityContent(state: state, staleDate: nil)

    switch method {
    case "liveSupported":
      result(ActivityAuthorizationInfo().areActivitiesEnabled)
    case "liveIds":
      result(running.map(\.attributes.id))
    case "liveStart":
      if !mine.isEmpty {
        Task {
          for activity in mine { await activity.update(content) }
        }
        result(true)
        return
      }

      let attributes = KomeroActivityAttributes(
        id: id,
        kind: args["kind"] as? String ?? "",
        title: args["title"] as? String ?? "",
        url: args["url"] as? String ?? ""
      )

      do {
        _ = try Activity.request(attributes: attributes, content: content, pushType: nil)
        result(true)
      } catch {
        // Switched off in Settings, or too many already running.
        result(false)
      }
    case "liveUpdate":
      Task {
        for activity in mine { await activity.update(content) }
      }
      result(!mine.isEmpty)
    case "liveEnd":
      // With a last state it stays readable on the Lock Screen for a while;
      // without one it goes at once.
      let last = args["headline"] == nil ? nil : content
      Task {
        for activity in mine {
          await activity.end(last, dismissalPolicy: last == nil ? .immediate : .default)
        }
      }
      result(!mine.isEmpty)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
