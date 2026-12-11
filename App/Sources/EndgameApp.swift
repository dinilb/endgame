import CoachCore
import SwiftUI

@main
struct EndgameApp: App {
  @State private var app = AppModel()

  var body: some Scene {
    WindowGroup {
      RootView()
        .environment(app)
        .tint(Theme.accent)
    }
  }
}

struct RootView: View {
  @Environment(AppModel.self) private var app

  var body: some View {
    @Bindable var app = app
    TabView(selection: $app.tab) {
      NavigationStack { HomeView() }
        .tabItem { Label("Home", systemImage: "house") }
        .tag(AppModel.Tab.home)
      NavigationStack { PlayTab() }
        .tabItem { Label("Play", systemImage: "checkerboard.rectangle") }
        .tag(AppModel.Tab.play)
      NavigationStack { PuzzlesView() }
        .tabItem { Label("Puzzles", systemImage: "puzzlepiece") }
        .tag(AppModel.Tab.puzzles)
      NavigationStack { HistoryView() }
        .tabItem { Label("History", systemImage: "clock") }
        .tag(AppModel.Tab.history)
    }
  }
}
