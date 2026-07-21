import SwiftUI

enum PaletideWindowID {
  static let themeDesigner = "theme-designer"
}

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

    Window("Paletide 设计师模式", id: PaletideWindowID.themeDesigner) {
      ThemeDesignerWindowHost()
        .environmentObject(model)
    }
    .defaultSize(width: 1_240, height: 760)
    .windowResizability(.contentMinSize)

    MenuBarExtra("Paletide", systemImage: "paintpalette.fill") {
      MenuBarView()
        .environmentObject(model)
    }
    .menuBarExtraStyle(.menu)
  }
}
