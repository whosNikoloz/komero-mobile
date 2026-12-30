// Compiled into BOTH the app (Runner) and the widget extension: what the two
// processes hand each other. They share no memory, only the App Group.

import ActivityKit
import AppIntents
import Foundation
import Security

enum KomeroShared {
  /// Also written in Runner.entitlements and KomeroWidgets.entitlements. If the
  /// bundle id changes, change all three together.
  static let appGroup = "group.ge.komero.komeroMobile"

  static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

  static var cacheDirectory: URL? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
      .appendingPathComponent("widget-cache", isDirectory: true)
  }

  // MARK: Session

  struct Session: Codable, Equatable {
    var token: String
    /// The store open in the app; a widget may be set to another one.
    var domain: String
    var api: String
  }

  /// The operator's token opens the whole store, so it goes through the
  /// keychain. An App Group id is a valid keychain access group.
  private static var keychainQuery: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "komero.widgets",
      kSecAttrAccount as String: "session",
      kSecAttrAccessGroup as String: appGroup,
    ]
  }

  static func loadSession() -> Session? {
    var query = keychainQuery
    query[kSecReturnData as String] = true

    var item: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
      let data = item as? Data
    else { return nil }

    return try? JSONDecoder().decode(Session.self, from: data)
  }

  static func saveSession(_ session: Session?) {
    SecItemDelete(keychainQuery as CFDictionary)

    guard let session, let data = try? JSONEncoder().encode(session) else { return }

    var query = keychainQuery
    query[kSecValueData as String] = data
    // Widgets refresh while the phone is locked; ThisDeviceOnly keeps the
    // token out of backups.
    query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    SecItemAdd(query as CFDictionary, nil)
  }

  // MARK: Preferences and routes

  static let localeKey = "locale"
  static let lowStockKey = "lowStock"
  static let storeNamesKey = "storeNames"
  static let routeKey = "pendingRoute"
  static let routeNotification = Notification.Name("KomeroPendingRoute")
}

/// One shape for every live activity: words chosen by the app (already in the
/// operator's language) and a progress of `done` out of `total`.
@available(iOS 16.2, *)
struct KomeroActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var headline: String
    var detail: String
    var done: Int
    var total: Int
    var updatedAt: Date
  }

  var id: String
  /// `count` or `order`; picks the icon.
  var kind: String
  var title: String
  var url: String
}

/// Behind the Control Center buttons. `openAppWhenRun` runs `perform` in the
/// app's own process, which is why this type has to be in both targets.
@available(iOS 17.0, *)
struct OpenKomeroIntent: AppIntent {
  static let title: LocalizedStringResource = "Open in Komero"
  static let openAppWhenRun = true
  static let isDiscoverable = false

  @Parameter(title: "Screen")
  var screen: String

  init() {}

  init(_ screen: String) {
    self.screen = screen
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    // Kept as well as announced: on a cold start nobody is listening yet.
    KomeroShared.defaults?.set("komero://open/\(screen)", forKey: KomeroShared.routeKey)
    NotificationCenter.default.post(name: KomeroShared.routeNotification, object: nil)

    return .result()
  }
}
