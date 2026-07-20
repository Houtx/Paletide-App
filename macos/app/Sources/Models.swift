import Foundation

enum AppSection: String, CaseIterable, Identifiable {
  case themes
  case license
  case system
  case about

  var id: String { rawValue }

  var title: String {
    switch self {
    case .themes: return "主题库"
    case .license: return "授权管理"
    case .system: return "运行状态"
    case .about: return "关于与更新"
    }
  }

  var symbol: String {
    switch self {
    case .themes: return "paintpalette"
    case .license: return "key.fill"
    case .system: return "gauge"
    case .about: return "info.circle"
    }
  }
}

struct AppUpdateResult: Equatable, Sendable {
  let currentVersion: String
  let latestVersion: String
  let isUpdateAvailable: Bool
  let checkedAt: Date
}

struct AppUpdateState: Equatable {
  enum Phase: Equatable {
    case idle
    case checking
    case completed
    case failed
  }

  let phase: Phase
  let currentVersion: String
  let latestVersion: String?
  let isUpdateAvailable: Bool
  let lastCheckedAt: Date?
  let message: String

  static func idle(currentVersion: String) -> AppUpdateState {
    AppUpdateState(
      phase: .idle,
      currentVersion: currentVersion,
      latestVersion: nil,
      isUpdateAvailable: false,
      lastCheckedAt: nil,
      message: "尚未检查更新"
    )
  }

  func checking() -> AppUpdateState {
    AppUpdateState(
      phase: .checking,
      currentVersion: currentVersion,
      latestVersion: latestVersion,
      isUpdateAvailable: isUpdateAvailable,
      lastCheckedAt: lastCheckedAt,
      message: "正在连接 GitHub 检查更新…"
    )
  }

  func completed(with result: AppUpdateResult) -> AppUpdateState {
    AppUpdateState(
      phase: .completed,
      currentVersion: result.currentVersion,
      latestVersion: result.latestVersion,
      isUpdateAvailable: result.isUpdateAvailable,
      lastCheckedAt: result.checkedAt,
      message: result.isUpdateAvailable
        ? "Paletide v\(result.latestVersion) 已发布"
        : "当前已是最新版本"
    )
  }

  func failed(message: String) -> AppUpdateState {
    AppUpdateState(
      phase: .failed,
      currentVersion: currentVersion,
      latestVersion: latestVersion,
      isUpdateAvailable: isUpdateAvailable,
      lastCheckedAt: lastCheckedAt,
      message: message
    )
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

struct ThemePreviewFocus: Equatable, Hashable {
  let x: Double
  let y: Double
}

enum ThemeArtworkZoom {
  static let defaultValue = 1.0
  static let minimum = 1.0
  static let maximum = 3.0

  static func clamp(_ value: Double) -> Double {
    guard value.isFinite else { return defaultValue }
    return min(maximum, max(minimum, value))
  }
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
      return .topBanner
    case .auto:
      return .taskBackground
    }
  }

  func detail(forAspectRatio aspectRatio: Double) -> String {
    switch self {
    case .auto:
      switch previewStyle(forAspectRatio: aspectRatio) {
      case .topBanner:
        return "自动推荐：当前图片为超宽图，将只显示在任务页顶部。"
      case .windowBackground:
        return "自动推荐：当前图片较宽，将作为整窗柔和背景。"
      case .taskBackground:
        return "自动推荐：当前图片将在任务区柔和铺满。"
      case .hidden:
        return "任务页不显示图片。"
      }
    case .ambient:
      return previewStyle(forAspectRatio: aspectRatio) == .windowBackground
        ? "当前图片较宽，将作为整窗柔和背景。"
        : "图片铺满任务区并降低存在感，适合大多数图片。"
    case .banner:
      return "图片只显示在任务页顶部，正文和输入区域保持清晰。"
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
  let zoom: Double?
  let safeArea: String?
  let taskMode: String?
}

enum ThemeArtworkRole: String, CaseIterable, Identifiable, Codable {
  case homeHero
  case homeBackground
  case taskBackground

  var id: String { rawValue }

  var title: String {
    switch self {
    case .homeHero: return "首页顶部窗口图"
    case .homeBackground: return "首页背景图"
    case .taskBackground: return "任务页背景图"
    }
  }

  var detail: String {
    switch self {
    case .homeHero: return "显示在首页顶部窗口中；推荐 2400 × 600 的宽幅图片。"
    case .homeBackground: return "铺在整个首页内容后方；推荐 1920 × 1200 的图片。"
    case .taskBackground: return "铺在对话与任务内容后方；推荐 1920 × 1200 的图片。"
    }
  }

  var symbol: String {
    switch self {
    case .homeHero: return "rectangle.on.rectangle"
    case .homeBackground: return "house"
    case .taskBackground: return "bubble.left.and.bubble.right"
    }
  }

  var previewAspectRatio: Double {
    switch self {
    case .homeHero: return 5.6
    case .homeBackground, .taskBackground: return 16.0 / 10.0
    }
  }

  var fileArgument: String {
    switch self {
    case .homeHero: return "--home-hero-file"
    case .homeBackground: return "--home-background-file"
    case .taskBackground: return "--task-background-file"
    }
  }

  var focusXArgument: String {
    switch self {
    case .homeHero: return "--home-hero-focus-x"
    case .homeBackground: return "--home-background-focus-x"
    case .taskBackground: return "--task-background-focus-x"
    }
  }

  var focusYArgument: String {
    switch self {
    case .homeHero: return "--home-hero-focus-y"
    case .homeBackground: return "--home-background-focus-y"
    case .taskBackground: return "--task-background-focus-y"
    }
  }

  var zoomArgument: String {
    switch self {
    case .homeHero: return "--home-hero-zoom"
    case .homeBackground: return "--home-background-zoom"
    case .taskBackground: return "--task-background-zoom"
    }
  }
}

struct ThemeArtworkMetadata: Codable, Hashable {
  let image: String
  let focusX: Double?
  let focusY: Double?
  let zoom: Double?
}

struct ThemeArtworksMetadata: Codable, Hashable {
  let homeHero: ThemeArtworkMetadata?
  let homeBackground: ThemeArtworkMetadata?
  let taskBackground: ThemeArtworkMetadata?

  func artwork(for role: ThemeArtworkRole) -> ThemeArtworkMetadata? {
    switch role {
    case .homeHero: return homeHero
    case .homeBackground: return homeBackground
    case .taskBackground: return taskBackground
    }
  }
}

struct ThemeMetadata: Codable, Hashable {
  let schemaVersion: Int
  let id: String
  let name: String
  let tagline: String?
  let image: String
  let appearance: String?
  let art: ThemeArtMetadata?
  let artworks: ThemeArtworksMetadata?

  func artwork(for role: ThemeArtworkRole) -> ThemeArtworkMetadata {
    if let artwork = artworks?.artwork(for: role) {
      return ThemeArtworkMetadata(
        image: artwork.image,
        focusX: artwork.focusX ?? art?.focusX,
        focusY: artwork.focusY ?? art?.focusY,
        zoom: ThemeArtworkZoom.clamp(
          artwork.zoom ?? art?.zoom ?? ThemeArtworkZoom.defaultValue
        )
      )
    }
    return ThemeArtworkMetadata(
      image: image,
      focusX: art?.focusX,
      focusY: art?.focusY,
      zoom: ThemeArtworkZoom.clamp(art?.zoom ?? ThemeArtworkZoom.defaultValue)
    )
  }
}

struct ThemeItem: Identifiable, Hashable {
  let libraryID: String
  let metadata: ThemeMetadata
  let directoryURL: URL
  let imageURL: URL
  let previewFocus: ThemePreviewFocus
  let previewZoom: Double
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
  let liveRemoved: Bool?
  let themeName: String

  static let off = EngineStatus(
    session: "off",
    port: 9341,
    injectorAlive: false,
    cdpOk: false,
    codexRunning: false,
    liveRemoved: nil,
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

struct ThemeImportArtwork {
  let imageURL: URL
  let focusX: Double?
  let focusY: Double?
  let zoom: Double

  init(
    imageURL: URL,
    focusX: Double?,
    focusY: Double?,
    zoom: Double = ThemeArtworkZoom.defaultValue
  ) {
    self.imageURL = imageURL
    self.focusX = focusX
    self.focusY = focusY
    self.zoom = ThemeArtworkZoom.clamp(zoom)
  }

  init(
    imageURL: URL,
    automaticFocus: Bool,
    manualFocus: ThemePreviewFocus,
    analyzedFocus: ThemePreviewFocus?,
    zoom: Double = ThemeArtworkZoom.defaultValue
  ) {
    let focus = ThemeArtworkFocus.resolve(
      automaticFocus: automaticFocus,
      manualFocus: manualFocus,
      analyzedFocus: analyzedFocus
    )
    self.init(imageURL: imageURL, focusX: focus.x, focusY: focus.y, zoom: zoom)
  }

  func commandLineArguments(for role: ThemeArtworkRole) -> [String] {
    var arguments = [role.fileArgument, imageURL.path]
    if let focusX {
      arguments.append(contentsOf: [role.focusXArgument, Self.format(focusX)])
    }
    if let focusY {
      arguments.append(contentsOf: [role.focusYArgument, Self.format(focusY)])
    }
    arguments.append(contentsOf: [role.zoomArgument, Self.format(zoom)])
    return arguments
  }

  private static func format(_ value: Double) -> String {
    String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), value)
  }
}

enum ThemeArtworkFocus {
  static func resolve(
    automaticFocus: Bool,
    manualFocus: ThemePreviewFocus,
    analyzedFocus: ThemePreviewFocus?
  ) -> ThemePreviewFocus {
    automaticFocus ? (analyzedFocus ?? manualFocus) : manualFocus
  }
}

struct ThemeImportArtworks {
  let homeHero: ThemeImportArtwork
  let homeBackground: ThemeImportArtwork
  let taskBackground: ThemeImportArtwork

  func artwork(for role: ThemeArtworkRole) -> ThemeImportArtwork {
    switch role {
    case .homeHero: return homeHero
    case .homeBackground: return homeBackground
    case .taskBackground: return taskBackground
    }
  }
}

struct ThemeImportOptions {
  let name: String
  let appearance: ThemeAppearance
  let safeArea: ThemeSafeArea
  let taskMode: ThemeTaskMode
  let artworks: ThemeImportArtworks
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

  var bannerMessage: String {
    switch self {
    case .ready:
      return "现在可以一键切换主题。"
    case .install:
      return "安装本地主题组件后即可一键切换主题。"
    case .repair:
      return "本地主题组件不完整，修复后即可继续使用。"
    case .update:
      return "当前主题组件版本较旧，更新后即可使用新版主题。"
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
    case manageLicense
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
