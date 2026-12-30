import CryptoKit
import Foundation

/// The widgets ask the API themselves, so they stay current with the app
/// closed. Same routes and headers as `lib/src/core/net/api_client.dart`.
struct Api {
  enum Failure: Error {
    case signedOut
    case denied
    case unreachable
  }

  struct Answer {
    let json: Any
    /// When this answer left the server; older than now if it is the copy
    /// kept for a phone without a signal.
    let date: Date
  }

  let session: KomeroShared.Session
  let store: String

  init(store: String?) throws {
    guard let session = KomeroShared.loadSession() else { throw Failure.signedOut }

    self.session = session
    self.store = store ?? session.domain
  }

  func get(_ path: String, _ query: [String: String] = [:], platform: Bool = false)
    async throws -> Answer
  {
    guard var parts = URLComponents(string: session.api + path) else {
      throw Failure.unreachable
    }

    if !query.isEmpty {
      parts.queryItems = query.sorted { $0.key < $1.key }
        .map { URLQueryItem(name: $0.key, value: $0.value) }
    }

    guard let url = parts.url else { throw Failure.unreachable }

    var request = URLRequest(url: url, timeoutInterval: 15)
    request.cachePolicy = .reloadIgnoringLocalCacheData
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    request.setValue("app", forHTTPHeaderField: "X-Komero-Client")
    request.setValue("Bearer \(session.token)", forHTTPHeaderField: "Authorization")
    // A platform call has no store; sending both answers 500.
    if platform {
      request.setValue("1", forHTTPHeaderField: "MAIN")
    } else {
      request.setValue(store, forHTTPHeaderField: "X-Client-Domain")
    }

    let file = cacheFile(for: url)

    do {
      let (data, response) = try await Self.http.data(for: request)

      switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
      case 200..<300:
        let json = try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
        // Signed out while this was in flight: do not write it back.
        if KomeroShared.loadSession()?.token == session.token { keep(data, in: file) }
        return Answer(json: Self.camel(json), date: Date())
      case 401: throw Failure.signedOut
      case 403: throw Failure.denied
      default: throw Failure.unreachable
      }
    } catch let failure as Failure where failure != .unreachable {
      throw failure
    } catch {
      guard let file, let data = try? Data(contentsOf: file),
        let json = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
      else { throw Failure.unreachable }

      let written = try? file.resourceValues(forKeys: [.contentModificationDateKey])
      return Answer(
        json: Self.camel(json), date: written?.contentModificationDate ?? .distantPast)
    }
  }

  /// No URLCache: it would keep a store's takings on disk past sign-out.
  private static let http = URLSession(configuration: .ephemeral)

  private func cacheFile(for url: URL) -> URL? {
    let digest = SHA256.hash(data: Data("\(store) \(url.absoluteString)".utf8))
    let name = digest.map { String(format: "%02x", $0) }.joined()
    return KomeroShared.cacheDirectory?.appendingPathComponent(name)
  }

  private func keep(_ data: Data, in file: URL?) {
    guard let file else { return }

    let manager = FileManager.default
    let directory = file.deletingLastPathComponent()
    try? manager.createDirectory(at: directory, withIntermediateDirectories: true)
    try? data.write(
      to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])

    // The dates are part of the key, so every day leaves a file behind.
    let old = Date().addingTimeInterval(-2 * 86_400)
    let files =
      (try? manager.contentsOfDirectory(
        at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
    for other in files {
      let date = try? other.resourceValues(forKeys: [.contentModificationDateKey])
        .contentModificationDate
      if let date, date < old { try? manager.removeItem(at: other) }
    }
  }

  /// Some order routes answer in PascalCase.
  private static func camel(_ value: Any) -> Any {
    if let map = value as? [String: Any] {
      return Dictionary(
        map.map { ($0.key.prefix(1).lowercased() + $0.key.dropFirst(), camel($0.value)) },
        uniquingKeysWith: { first, _ in first })
    }
    if let list = value as? [Any] { return list.map(camel) }
    return value
  }
}

// MARK: Reading loose JSON

typealias Json = [String: Any]

extension Dictionary where Key == String, Value == Any {
  func number(_ key: String) -> Double {
    if let number = self[key] as? NSNumber { return number.doubleValue }
    return Double(self[key] as? String ?? "") ?? 0
  }

  func text(_ key: String) -> String {
    if let text = self[key] as? String { return text }
    return (self[key] as? NSNumber)?.stringValue ?? ""
  }

  func map(_ key: String) -> Json { self[key] as? Json ?? [:] }
  func list(_ key: String) -> [Json] { self[key] as? [Json] ?? [] }
}
