import SwiftUI
import WatchKit

private extension Color {
  static let obsidian = Color(red: 5 / 255, green: 5 / 255, blue: 5 / 255)
  static let surface = Color(red: 20 / 255, green: 22 / 255, blue: 30 / 255)
  static let cyanAccent = Color(red: 0, green: 212 / 255, blue: 237 / 255)
  static let mintAccent = Color(red: 0, green: 229 / 255, blue: 163 / 255)
  static let coralAccent = Color(red: 1, green: 92 / 255, blue: 108 / 255)
}

struct ContentView: View {
  @EnvironmentObject var session: WatchSessionManager
  @State private var selectedTab: Int = 0

  var body: some View {
    TabView(selection: $selectedTab) {
      TodayWatchView()
        .tag(0)
      QuickCueWatchView(onLogged: { selectedTab = 0 })
        .tag(1)
      SosBreathingWatchView()
        .tag(2)
    }
    .tabViewStyle(.page)
    .background(Color.obsidian)
  }
}

struct TodayWatchView: View {
  @EnvironmentObject var session: WatchSessionManager

  private var progress: Double {
    guard let target = session.todayTarget, target > 0 else {
      return session.todayPouches > 0 ? 0.35 : 0.0
    }
    return min(1.0, Double(session.todayPouches) / Double(target))
  }

  private var isOverTarget: Bool {
    guard let target = session.todayTarget else { return false }
    return session.todayPouches > target
  }

  private var ringColor: Color {
    isOverTarget ? .coralAccent : .cyanAccent
  }

  private var timeSinceText: String {
    guard let last = session.lastPouchDate else {
      return session.zeroStreakDays > 0 ? "\(session.zeroStreakDays)d zero" : "No logs today"
    }
    let mins = max(0, Int(Date().timeIntervalSince(last) / 60))
    if mins < 60 { return "\(mins)m ago" }
    let hrs = mins / 60
    let rem = mins % 60
    return "\(hrs)h \(rem)m ago"
  }

  var body: some View {
    VStack(spacing: 8) {
      ZStack {
        Circle()
          .stroke(Color.white.opacity(0.12), lineWidth: 8)
        Circle()
          .trim(from: 0, to: progress)
          .stroke(ringColor, style: StrokeStyle(lineWidth: 8, lineCap: .round))
          .rotationEffect(.degrees(-90))
          .animation(.easeOut(duration: 0.3), value: progress)

        VStack(spacing: 1) {
          Text(
            session.todayTarget != nil
              ? "\(session.todayPouches)/\(session.todayTarget!)"
              : "\(session.todayPouches)"
          )
          .font(.system(size: 22, weight: .heavy, design: .rounded))
          .foregroundColor(.white)

          Text(timeSinceText)
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(.gray)
        }
      }
      .frame(width: 84, height: 84)

      if let banner = session.statusBanner {
        Text(banner)
          .font(.system(size: 11, weight: .semibold))
          .foregroundColor(.mintAccent)
          .lineLimit(1)
      }

      HStack(spacing: 6) {
        Button {
          session.logPouch()
        } label: {
          Label("Log", systemImage: "plus.circle.fill")
            .font(.system(size: 14, weight: .bold))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(.cyanAccent)
        .foregroundColor(.black)

        if session.canUndo {
          Button {
            session.undoLastPouch()
          } label: {
            Image(systemName: "arrow.uturn.backward")
              .font(.system(size: 13, weight: .bold))
          }
          .buttonStyle(.bordered)
          .tint(.gray)
          .frame(width: 42)
        }
      }
    }
    .padding(.horizontal, 6)
  }
}

struct QuickCueWatchView: View {
  @EnvironmentObject var session: WatchSessionManager
  let onLogged: () -> Void

  var body: some View {
    List {
      Section("Log With Cue") {
        ForEach(session.cues) { cue in
          Button {
            session.logPouch(cue: cue)
            onLogged()
          } label: {
            HStack {
              Text(cue.name)
                .font(.system(size: 14, weight: .semibold))
              Spacer()
              Image(systemName: "plus.circle")
                .foregroundColor(.cyanAccent)
            }
          }
        }
      }
    }
  }
}

struct SosBreathingWatchView: View {
  @State private var active = false
  @State private var phaseIndex = 0
  @State private var secondsLeft = 4
  @State private var timer: Timer? = nil

  private let phases: [(label: String, duration: Int, scale: CGFloat)] = [
    ("Inhale", 4, 1.0),
    ("Hold", 4, 1.0),
    ("Exhale", 6, 0.58),
  ]

  var body: some View {
    let current = phases[phaseIndex]
    VStack(spacing: 10) {
      ZStack {
        Circle()
          .fill(Color.cyanAccent.opacity(0.22))
          .frame(width: 78, height: 78)
          .scaleEffect(active ? current.scale : 0.65)
          .animation(.easeInOut(duration: 1.0), value: phaseIndex)
          .animation(.easeInOut(duration: 0.4), value: active)

        VStack(spacing: 2) {
          Text(active ? current.label : "SOS")
            .font(.system(size: 14, weight: .bold))
            .foregroundColor(.white)
          if active {
            Text("\(secondsLeft)s")
              .font(.system(size: 12, weight: .semibold))
              .foregroundColor(.cyanAccent)
          }
        }
      }

      Button(active ? "Stop" : "Start Breathe") {
        if active {
          stopBreathing()
        } else {
          startBreathing()
        }
      }
      .buttonStyle(.borderedProminent)
      .tint(active ? .coralAccent : .mintAccent)
      .foregroundColor(.black)
    }
    .onDisappear {
      stopBreathing()
    }
  }

  private func startBreathing() {
    active = true
    phaseIndex = 0
    secondsLeft = phases[0].duration
    WKInterfaceDevice.current().play(.start)

    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
      if secondsLeft > 1 {
        secondsLeft -= 1
      } else {
        phaseIndex = (phaseIndex + 1) % phases.count
        secondsLeft = phases[phaseIndex].duration
        WKInterfaceDevice.current().play(phaseIndex == 0 ? .directionUp : .click)
      }
    }
  }

  private func stopBreathing() {
    active = false
    timer?.invalidate()
    timer = nil
  }
}
