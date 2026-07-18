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
    case .auto: return "自动"
    case .left: return "左侧"
    case .right: return "右侧"
    case .center: return "居中"
    case .none: return "不保留"
    }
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
    case .auto: return "自动"
    case .ambient: return "柔和背景"
    case .banner: return "顶部横幅"
    case .off: return "不显示"
    }
  }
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

struct UserNotice: Identifiable {
  enum Kind {
    case information
    case error
  }

  let id = UUID()
  let kind: Kind
  let title: String
  let message: String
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
