import Foundation

enum AppSection: String, CaseIterable, Identifiable {
  case themes
  case system
  case about

  var id: String { rawValue }

  var title: String {
    switch self {
    case .themes: return "主题库"
    case .system: return "运行状态"
    case .about: return "关于与隐私"
    }
  }

  var symbol: String {
    switch self {
    case .themes: return "paintpalette"
    case .system: return "gauge"
    case .about: return "info.circle"
    }
  }
}

enum ThemeAppearance: String, CaseIterable, Identifiable, Codable {
  case auto
  case light
  case dark

  var id: String { rawValue }

  var title: String {
    switch self {
    case .auto: return "自动"
    case .light: return "浅色"
    case .dark: return "深色"
    }
  }

  var detail: String {
    switch self {
    case .auto: return "跟随 Codex 当前外观；预览暂按这台 Mac 的外观显示。"
    case .light: return "主题固定使用浅色界面。"
    case .dark: return "主题固定使用深色界面。"
    }
  }
}

enum ThemeSafeArea: String, CaseIterable, Identifiable, Codable {
  case auto
  case left
  case right
  case center
  case none

  var id: String { rawValue }

  var title: String {
    switch self {
    case .auto: return "自动推荐"
    case .left: return "靠左"
    case .right: return "靠右"
    case .center: return "居中"
    case .none: return "不预留"
    }
  }

  var detail: String {
    switch self {
    case .auto: return "应用时分析图片，把首页文字放到较空的一侧；判断不明显时居中。"
    case .left: return "首页文字靠左，适合主体位于右侧的图片。"
    case .right: return "首页文字靠右，适合主体位于左侧的图片。"
    case .center: return "首页文字居中，适合主体分布在画面两侧的图片。"
    case .none: return "不单独预留文字区域，首页文字会覆盖在图片上。"
    }
  }

  var previewPlacement: ThemeContentPreviewPlacement {
    switch self {
    case .auto: return .automatic
    case .left: return .leading
    case .right: return .trailing
    case .center: return .center
    case .none: return .unreserved
    }
  }

  func resolved(using inferred: ThemeSafeArea?) -> ThemeSafeArea {
    guard self == .auto else { return self }
    switch inferred {
    case .left, .right, .center: return inferred ?? .center
    default: return .center
    }
  }

  func previewFocus(
    automaticFocus: Bool,
    manualX: Double,
    manualY: Double,
    inferredSafeArea: ThemeSafeArea?,
    inferredX: Double?,
    inferredY: Double?
  ) -> ThemePreviewFocus {
    let resolvedSafeArea = resolved(using: inferredSafeArea)
    var x = automaticFocus ? (inferredX ?? 0.5) : manualX
    let y = automaticFocus ? (inferredY ?? 0.5) : manualY
    if resolvedSafeArea == .left { x = 1 }
    if resolvedSafeArea == .right { x = 0 }
    return ThemePreviewFocus(
      x: min(1, max(0, x)),
      y: min(1, max(0, y))
    )
  }
}

enum ThemeContentPreviewPlacement: String, CaseIterable {
  case automatic
  case leading
  case trailing
  case center
  case unreserved
}

struct ThemePreviewFocus: Equatable {
  let x: Double
  let y: Double
}

enum ThemeTaskMode: String, CaseIterable, Identifiable, Codable {
  case auto
  case ambient
  case banner
  case off

  var id: String { rawValue }

  var title: String {
    switch self {
    case .auto: return "自动推荐"
    case .ambient: return "柔和铺满"
    case .banner: return "顶部横幅"
    case .off: return "隐藏图片"
    }
  }

  func resolved(forAspectRatio aspectRatio: Double) -> ThemeTaskMode {
    guard self == .auto else { return self }
    return aspectRatio >= 2.25 ? .banner : .ambient
  }

  func previewStyle(forAspectRatio aspectRatio: Double) -> ThemeTaskPreviewStyle {
    switch resolved(forAspectRatio: aspectRatio) {
    case .off:
      return .hidden
    case .ambient:
      return aspectRatio >= 1.75 ? .windowBackground : .taskBackground
    case .banner:
      if aspectRatio >= 1.75 { return .windowBackground }
      return aspectRatio >= 1.45 ? .taskBackground : .topBanner
    case .auto:
      return .taskBackground
    }
  }

  func detail(forAspectRatio aspectRatio: Double) -> String {
    switch self {
    case .auto:
      return previewStyle(forAspectRatio: aspectRatio) == .windowBackground
        ? "自动推荐：当前图片较宽，将作为整窗柔和背景。"
        : "自动推荐：当前图片将在任务区柔和铺满。"
    case .ambient:
      return previewStyle(forAspectRatio: aspectRatio) == .windowBackground
        ? "当前图片较宽，将作为整窗柔和背景。"
        : "图片铺满任务区并降低存在感，适合大多数图片。"
    case .banner:
      switch previewStyle(forAspectRatio: aspectRatio) {
      case .topBanner:
        return "图片集中显示在任务页顶部，让正文区域更清晰。"
      case .taskBackground:
        return "当前图片较宽，选择横幅后会铺满任务区。"
      case .windowBackground:
        return "当前图片较宽，选择横幅后会铺满整个窗口。"
      case .hidden:
        return "任务页不显示图片。"
      }
    case .off:
      return "任务页只保留主题配色；首页仍会显示图片。"
    }
  }
}

enum ThemeTaskPreviewStyle: String, CaseIterable {
  case taskBackground
  case topBanner
  case windowBackground
  case hidden
}

struct ThemeArtMetadata: Codable, Hashable {
  let focusX: Double?
  let focusY: Double?
  let safeArea: String?
  let taskMode: String?
}

struct ThemeMetadata: Codable, Hashable {
  let schemaVersion: Int
  let id: String
  let name: String
  let tagline: String?
  let image: String
  let appearance: String?
  let art: ThemeArtMetadata?
}

struct ThemeItem: Identifiable, Hashable {
  let libraryID: String
  let metadata: ThemeMetadata
  let directoryURL: URL
  let imageURL: URL
  let modifiedAt: Date

  var id: String { libraryID }
  var name: String { metadata.name }
  var tagline: String { metadata.tagline ?? "" }
  var metadataID: String { metadata.id }
  var isBuiltIn: Bool { libraryID.hasPrefix("preset-") }
}

struct EngineStatus: Codable, Equatable {
  let session: String
  let port: Int
  let injectorAlive: Bool
  let cdpOk: Bool
  let codexRunning: Bool
  let themeName: String

  static let off = EngineStatus(
    session: "off",
    port: 9341,
    injectorAlive: false,
    cdpOk: false,
    codexRunning: false,
    themeName: ""
  )

  var isActive: Bool { session == "active" && injectorAlive }

  var sessionTitle: String {
    switch session {
    case "active": return "已启用"
    case "paused": return "已暂停"
    case "stale", "unknown": return "需要检查"
    default: return "未启用"
    }
  }
}

struct ImportSelection: Identifiable {
  let id = UUID()
  let imageURL: URL
}

struct ThemeImportOptions {
  let name: String
  let appearance: ThemeAppearance
  let safeArea: ThemeSafeArea
  let taskMode: ThemeTaskMode
  let focusX: Double?
  let focusY: Double?
}

enum ComponentSetupState: Equatable {
  case ready
  case install
  case repair
  case update

  init(isInstalled: Bool, needsSetup: Bool, installedVersion: String) {
    guard needsSetup else {
      self = .ready
      return
    }
    if isInstalled {
      self = .update
    } else if installedVersion.isEmpty {
      self = .install
    } else {
      self = .repair
    }
  }

  var blocksThemeApplication: Bool { self != .ready }

  var actionTitle: String {
    switch self {
    case .ready: return "重新安装组件"
    case .install: return "安装组件"
    case .repair: return "修复组件"
    case .update: return "更新组件"
    }
  }

  var promptTitle: String {
    switch self {
    case .ready: return "主题组件已就绪"
    case .install: return "请先安装主题组件"
    case .repair: return "请先修复主题组件"
    case .update: return "请先更新主题组件"
    }
  }

  var promptMessage: String {
    switch self {
    case .ready:
      return "现在可以应用主题。"
    case .install:
      return "Paletide 需要先安装本地主题组件。安装完成后，请再次执行刚才的操作。"
    case .repair:
      return "本地主题组件不完整。修复完成后，请再次执行刚才的操作。"
    case .update:
      return "当前主题组件版本较旧。更新完成后，请再次执行刚才的操作。"
    }
  }
}

struct UserNotice: Identifiable {
  enum Kind {
    case information
    case error
  }

  enum Action: Equatable {
    case installComponents
  }

  let id = UUID()
  let kind: Kind
  let title: String
  let message: String
  let action: Action?

  init(kind: Kind, title: String, message: String, action: Action? = nil) {
    self.kind = kind
    self.title = title
    self.message = message
    self.action = action
  }
}

struct CommandOutput {
  let standardOutput: String
  let standardError: String
  let exitCode: Int32
  let didTimeOut: Bool

  var combined: String {
    [standardOutput, standardError]
      .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
      .joined(separator: "\n")
  }
}

struct EngineCommandError: LocalizedError {
  let operation: String
  let output: CommandOutput

  var errorDescription: String? {
    let detail = output.combined.trimmingCharacters(in: .whitespacesAndNewlines)
    return detail.isEmpty ? "\(operation)失败。" : detail
  }
}
