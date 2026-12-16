import Foundation
import WatchConnectivity
import WatchKit

struct WatchCue: Identifiable, Equatable {
  let id: String
  let name: String
}

final class WatchSessionManager: NSObject, ObservableObject, WCSessionDelegate {
  static let shared = WatchSessionManager()

  @Published var todayPouches: Int = 0
  @Published var todayTarget: Int? = nil
  @Published var todayMg: Double = 0
  @Published var defaultProductName: String = "Pouch"
  @Published var defaultMg: Double = 6.0
  @Published var canUndo: Bool = false
  @Published var lastPouchDate: Date? = nil
  @Published var strategyLabel: String = "Gradual Reduction"
  @Published var zeroStreakDays: Int = 0
  @Published var cues: [WatchCue] = [
    WatchCue(id: "morning_coffee", name: "Morning Coffee"),
    WatchCue(id: "deep_work", name: "Deep Work"),
    WatchCue(id: "high_stress", name: "High Stress"),
  ]
  @Published var isReachable: Bool = false
  @Published var statusBanner: String? = nil

  private let defaultsKey = "depouch_watch_cached_context_v1"

  private override init() {
    super.init()
    if let cached = UserDefaults.standard.dictionary(forKey: defaultsKey) {
      applyContext(cached)
    }
    if WCSession.isSupported() {
      let session = WCSession.default
      session.delegate = self
      session.activate()
    }
  }

  func logPouch(cue: WatchCue? = nil) {
    WKInterfaceDevice.current().play(.click)

    // Optimistic local update so logging feels instantaneous on the wrist.
    todayPouches += 1
    todayMg += defaultMg
    canUndo = true
    lastPouchDate = Date()
    statusBanner = cue != nil ? "Logged • \(cue!.name)" : "Logged +1"

    var payload: [String: Any] = [
      "action": "logPouch",
      "timestampMs": Int(Date().timeIntervalSince1970 * 1000),
    ]
    if let cue = cue {
      payload["cueId"] = cue.id
      payload["cueLabel"] = cue.name
    }
    sendAction(payload)
  }

  func undoLastPouch() {
    guard canUndo else { return }
    WKInterfaceDevice.current().play(.directionDown)

    if todayPouches > 0 {
      todayPouches -= 1
      todayMg = max(0, todayMg - defaultMg)
    }
    statusBanner = "Undid last pouch"
    sendAction(["action": "undoLastPouch"])
  }

  func requestSync() {
    sendAction(["action": "requestSync"])
  }

  private func sendAction(_ payload: [String: Any]) {
    guard WCSession.isSupported() else { return }
    let session = WCSession.default
    if session.activationState != .activated {
      session.activate()
    }
    if session.isReachable {
      session.sendMessage(
        payload,
        replyHandler: { [weak self] reply in
          DispatchQueue.main.async {
            if reply["todayPouches"] != nil {
              self?.applyContext(reply)
            }
          }
        },
        errorHandler: { _ in
          session.transferUserInfo(payload)
        }
      )
    } else {
      session.transferUserInfo(payload)
    }
  }

  private func applyContext(_ dict: [String: Any]) {
    UserDefaults.standard.set(dict, forKey: defaultsKey)

    if let count = dict["todayPouches"] as? Int {
      todayPouches = count
    }
    if let target = dict["todayTarget"] as? Int {
      todayTarget = target
    } else if dict["todayTarget"] == nil && dict["todayPouches"] != nil {
      todayTarget = nil
    }
    if let mg = dict["todayMg"] as? Double {
      todayMg = mg
    }
    if let prodName = dict["defaultProductName"] as? String {
      defaultProductName = prodName
    }
    if let mg = dict["defaultMg"] as? Double {
      defaultMg = mg
    }
    if let undo = dict["canUndo"] as? Bool {
      canUndo = undo
    }
    if let label = dict["strategyLabel"] as? String {
      strategyLabel = label
    }
    if let streak = dict["zeroStreakDays"] as? Int {
      zeroStreakDays = streak
    }
    if let iso = dict["lastPouchIso"] as? String {
      let formatter = ISO8601DateFormatter()
      formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
      lastPouchDate = formatter.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
    } else if dict["todayPouches"] != nil {
      lastPouchDate = nil
    }
    if let rawCues = dict["cues"] as? [[String: Any]], !rawCues.isEmpty {
      let parsed = rawCues.compactMap { item -> WatchCue? in
        guard let id = item["id"] as? String,
              let name = item["name"] as? String else { return nil }
        return WatchCue(id: id, name: name)
      }
      if !parsed.isEmpty {
        cues = parsed
      }
    }
  }

  // MARK: - WCSessionDelegate

  func session(
    _ session: WCSession,
    activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    DispatchQueue.main.async {
      self.isReachable = session.isReachable
      if !session.receivedApplicationContext.isEmpty {
        self.applyContext(session.receivedApplicationContext)
      }
      if activationState == .activated && session.isReachable {
        self.requestSync()
      }
    }
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    DispatchQueue.main.async {
      self.isReachable = session.isReachable
      if session.isReachable {
        self.requestSync()
      }
    }
  }

  func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
    DispatchQueue.main.async {
      self.applyContext(applicationContext)
    }
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    DispatchQueue.main.async {
      self.applyContext(message)
    }
  }
}
