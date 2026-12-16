import SwiftUI

@main
struct DePouchWatchApp: App {
  @StateObject private var session = WatchSessionManager.shared

  var body: some Scene {
    WindowGroup {
      ContentView()
        .environmentObject(session)
    }
  }
}
