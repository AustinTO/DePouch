import Flutter
import Foundation
import WatchConnectivity

/// Native iOS <-> watchOS bridge using WatchConnectivity.
final class WatchSyncBridge: NSObject, WCSessionDelegate {
  static let shared = WatchSyncBridge()

  private var channel: FlutterMethodChannel?
  private var latestContext: [String: Any]?
  private var pendingActions: [(method: String, args: Any?)] = []

  private override init() {
    super.init()
  }

  func register(with messenger: FlutterBinaryMessenger) {
    let ch = FlutterMethodChannel(
      name: "com.puphr.depouch/watch",
      binaryMessenger: messenger
    )
    channel = ch

    ch.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      if call.method == "syncState", let raw = call.arguments as? [String: Any] {
        self.pushStateToWatch(raw)
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }

    if WCSession.isSupported() {
      let session = WCSession.default
      session.delegate = self
      if session.activationState != .activated {
        session.activate()
      }
    }

    flushPendingActions()
  }

  /// Strips NSNull values recursively because WCSession property-list payloads
  /// throw NSInvalidArgumentException if NSNull is present.
  private func sanitizeForPlist(_ value: Any) -> Any? {
    if value is NSNull {
      return nil
    }
    if let dict = value as? [String: Any] {
      var clean: [String: Any] = [:]
      for (k, v) in dict {
        if let sanitized = sanitizeForPlist(v) {
          clean[k] = sanitized
        }
      }
      return clean
    }
    if let array = value as? [Any] {
      return array.compactMap { sanitizeForPlist($0) }
    }
    return value
  }

  private func pushStateToWatch(_ raw: [String: Any]) {
    guard let clean = sanitizeForPlist(raw) as? [String: Any] else { return }
    latestContext = clean

    guard WCSession.isSupported() else { return }
    let session = WCSession.default
    guard session.activationState == .activated else { return }
    guard session.isPaired && session.isWatchAppInstalled else { return }

    try? session.updateApplicationContext(clean)
    if session.isReachable {
      session.sendMessage(clean, replyHandler: nil, errorHandler: nil)
    }
  }

  private func handleWatchPayload(_ payload: [String: Any]) {
    guard let action = payload["action"] as? String else { return }
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      if let ch = self.channel {
        ch.invokeMethod(action, arguments: payload)
      } else {
        self.pendingActions.append((method: action, args: payload))
      }
    }
  }

  private func flushPendingActions() {
    guard let ch = channel, !pendingActions.isEmpty else { return }
    let queued = pendingActions
    pendingActions.removeAll()
    for item in queued {
      ch.invokeMethod(item.method, arguments: item.args)
    }
  }

  // MARK: - WCSessionDelegate

  func session(
    _ session: WCSession,
    activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    guard activationState == .activated else { return }
    if let ctx = latestContext, session.isPaired, session.isWatchAppInstalled {
      try? session.updateApplicationContext(ctx)
    }
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) {
    session.activate()
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    handleWatchPayload(message)
  }

  func session(
    _ session: WCSession,
    didReceiveMessage message: [String: Any],
    replyHandler: @escaping ([String: Any]) -> Void
  ) {
    handleWatchPayload(message)
    replyHandler(latestContext ?? ["ack": true])
  }

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    handleWatchPayload(userInfo)
  }
}
