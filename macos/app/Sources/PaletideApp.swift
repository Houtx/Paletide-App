import SwiftUI

@main
struct PaletideApp: App {
  @StateObject private var model = AppModel()

  var body: some Scene {
    WindowGroup("Paletide") {
      RootView()
        .environmentObject(model)
        .frame(minWidth: 920, minHeight: 640)
    }
    .defaultSize(width: 1040, height: 720)
    .commands {
      CommandGroup(after: .appInfo) {
        Button("打开支持文件夹") { model.openSupportFolder() }
      }
      CommandGroup(replacing: .newItem) { }
    }

    MenuBarExtra("Paletide", systemImage: "paintpalette.fill") {
      MenuBarView()
        .environmentObject(model)
    }
    .menuBarExtraStyle(.menu)
  }
}
