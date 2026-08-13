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

enum ThemeEditorOrigin: Hashable {
  case create
  case edit(libraryID: String)
  case duplicate(sourceLibraryID: String)

  var operation: String {
    switch self {
    case .create: return "create"
    case .edit: return "update"
    case .duplicate: return "duplicate"
    }
  }

  var libraryID: String? {
    switch self {
    case .create: return nil
    case .edit(let libraryID): return libraryID
    case .duplicate(let sourceLibraryID): return sourceLibraryID
    }
  }

  var title: String {
    switch self {
    case .create: return "创建主题"
    case .edit: return "编辑主题"
    case .duplicate: return "基于主题创建"
    }
  }
}

struct ThemeSaveBaseline: Equatable {
  let libraryIDs: Set<String>
  let modifiedAtByLibraryID: [String: Date]

  func savedLibraryID(
    after currentModifiedAtByLibraryID: [String: Date],
    origin: ThemeEditorOrigin
  ) -> String? {
    switch origin {
    case .edit(let libraryID):
      guard let current = currentModifiedAtByLibraryID[libraryID],
        current != modifiedAtByLibraryID[libraryID]
      else { return nil }
      return libraryID
    case .create, .duplicate:
      return currentModifiedAtByLibraryID
        .filter { !libraryIDs.contains($0.key) }
        .sorted {
          if $0.value == $1.value { return $0.key < $1.key }
          return $0.value > $1.value
        }
        .first?.key
    }
  }
}

enum ThemePaletteMode: String, CaseIterable, Identifiable, Codable {
  case automatic
  case custom

  var id: String { rawValue }
  var title: String { self == .automatic ? "自动取色" : "自定义" }
}

enum ThemeColorsPersistenceMode: String, Codable, Hashable {
  case inherit
  case auto
  case custom
}

enum ThemeEffectsPersistenceMode: String, Codable, Hashable {
  case inherit
  case classic
  case custom
}

struct ThemeColors: Codable, Hashable {
  var background: String
  var panel: String
  var panelAlt: String
  var accent: String
  var accentAlt: String
  var secondary: String
  var highlight: String
  var text: String
  var muted: String
  var line: String

  static func defaults(for appearance: ThemeAppearance) -> ThemeColors {
    if appearance == .dark {
      return ThemeColors(
        background: "#0D1117", panel: "#151B23", panelAlt: "#1D2631",
        accent: "#58C8D8", accentAlt: "#83DEE8", secondary: "#E8B85C",
        highlight: "#EF7182", text: "#F2F6F8", muted: "#A1ADB5", line: "#3A8792"
      )
    }
    return ThemeColors(
      background: "#F3F5F7", panel: "#FFFFFF", panelAlt: "#E9EDF1",
      accent: "#C94F5D", accentAlt: "#E0717C", secondary: "#3F7F73",
      highlight: "#A53D49", text: "#20252B", muted: "#6D7680", line: "#B96A73"
    )
  }

  var normalized: ThemeColors {
    let fallback = ThemeColors.defaults(for: ThemeColorCodec.prefersDark(text: text, background: background) ? .dark : .light)
    return ThemeColors(
      background: ThemeColorCodec.hex(background) ?? fallback.background,
      panel: ThemeColorCodec.hex(panel) ?? fallback.panel,
      panelAlt: ThemeColorCodec.hex(panelAlt) ?? fallback.panelAlt,
      accent: ThemeColorCodec.hex(accent) ?? fallback.accent,
      accentAlt: ThemeColorCodec.hex(accentAlt) ?? fallback.accentAlt,
      secondary: ThemeColorCodec.hex(secondary) ?? fallback.secondary,
      highlight: ThemeColorCodec.hex(highlight) ?? fallback.highlight,
      text: ThemeColorCodec.hex(text) ?? fallback.text,
      muted: ThemeColorCodec.hex(muted) ?? fallback.muted,
      line: ThemeColorCodec.hex(line) ?? fallback.line
    )
  }
}

struct ThemeAccentRGB: Codable, Hashable {
  let red: Double
  let green: Double
  let blue: Double
}

enum ThemeAdaptivePalette {
  static func colors(sample: ThemeAccentRGB?, appearance: ThemeAppearance) -> ThemeColors {
    let source = sample ?? ThemeAccentRGB(red: 108, green: 126, blue: 136)
    let hsl = rgbToHSL(source)
    let hue = hsl.saturation < 0.12 ? 214 : hsl.hue
    let saturation = min(0.72, max(0.38, hsl.saturation))
    let isLight = appearance != .dark
    let accent = hslToRGB(hue: hue, saturation: saturation, lightness: isLight ? 0.42 : 0.66)
    let accentAlt = hslToRGB(
      hue: hue + 12,
      saturation: saturation * 0.82,
      lightness: isLight ? 0.52 : 0.73
    )
    let secondary = hslToRGB(
      hue: hue - 24,
      saturation: saturation * 0.64,
      lightness: isLight ? 0.56 : 0.62
    )
    let highlight = hslToRGB(
      hue: hue + 24,
      saturation: saturation * 0.76,
      lightness: isLight ? 0.36 : 0.58
    )
    func neutral(_ lightness: Double, _ chroma: Double) -> String {
      hex(hslToRGB(hue: hue, saturation: chroma, lightness: lightness))
    }
    return ThemeColors(
      background: neutral(isLight ? 0.965 : 0.055, isLight ? 0.07 : 0.045),
      panel: neutral(isLight ? 0.987 : 0.085, isLight ? 0.035 : 0.04),
      panelAlt: neutral(isLight ? 0.945 : 0.125, isLight ? 0.09 : 0.05),
      accent: hex(accent),
      accentAlt: hex(accentAlt),
      secondary: hex(secondary),
      highlight: hex(highlight),
      text: neutral(isLight ? 0.13 : 0.93, isLight ? 0.10 : 0.025),
      muted: neutral(isLight ? 0.42 : 0.69, isLight ? 0.08 : 0.03),
      line: hex(accent)
    )
  }

  private static func rgbToHSL(
    _ color: ThemeAccentRGB
  ) -> (hue: Double, saturation: Double, lightness: Double) {
    let values = [color.red, color.green, color.blue].map { min(255, max(0, $0)) / 255 }
    let maximum = values.max() ?? 0
    let minimum = values.min() ?? 0
    let lightness = (maximum + minimum) / 2
    guard maximum != minimum else { return (0, 0, lightness) }
    let delta = maximum - minimum
    let saturation = lightness > 0.5
      ? delta / (2 - maximum - minimum)
      : delta / (maximum + minimum)
    let hue: Double
    if maximum == values[0] {
      hue = (values[1] - values[2]) / delta + (values[1] < values[2] ? 6 : 0)
    } else if maximum == values[1] {
      hue = (values[2] - values[0]) / delta + 2
    } else {
      hue = (values[0] - values[1]) / delta + 4
    }
    return (hue * 60, saturation, lightness)
  }

  private static func hslToRGB(
    hue: Double,
    saturation: Double,
    lightness: Double
  ) -> ThemeAccentRGB {
    let normalizedHue = ((hue.truncatingRemainder(dividingBy: 360)) + 360)
      .truncatingRemainder(dividingBy: 360) / 360
    guard saturation != 0 else {
      let neutral = (lightness * 255).rounded()
      return ThemeAccentRGB(red: neutral, green: neutral, blue: neutral)
    }
    let q = lightness < 0.5
      ? lightness * (1 + saturation)
      : lightness + saturation - lightness * saturation
    let p = 2 * lightness - q
    func channel(_ offset: Double) -> Double {
      var value = normalizedHue + offset
      if value < 0 { value += 1 }
      if value > 1 { value -= 1 }
      if value < 1.0 / 6 { return p + (q - p) * 6 * value }
      if value < 0.5 { return q }
      if value < 2.0 / 3 { return p + (q - p) * (2.0 / 3 - value) * 6 }
      return p
    }
    return ThemeAccentRGB(
      red: channel(1.0 / 3) * 255,
      green: channel(0) * 255,
      blue: channel(-1.0 / 3) * 255
    )
  }

  private static func hex(_ color: ThemeAccentRGB) -> String {
    String(
      format: "#%02X%02X%02X",
      Int(min(255, max(0, color.red.rounded()))),
      Int(min(255, max(0, color.green.rounded()))),
      Int(min(255, max(0, color.blue.rounded())))
    )
  }
}

struct ThemeColorsMetadata: Codable, Hashable {
  let background: String?
  let panel: String?
  let panelAlt: String?
  let accent: String?
  let accentAlt: String?
  let secondary: String?
  let highlight: String?
  let text: String?
  let muted: String?
  let line: String?

  var isEmpty: Bool {
    [background, panel, panelAlt, accent, accentAlt, secondary, highlight, text, muted, line]
      .allSatisfy { $0 == nil }
  }

  func resolved(for appearance: ThemeAppearance) -> ThemeColors {
    let fallback = ThemeColors.defaults(for: appearance)
    return ThemeColors(
      background: ThemeColorCodec.hex(background ?? "") ?? fallback.background,
      panel: ThemeColorCodec.hex(panel ?? "") ?? fallback.panel,
      panelAlt: ThemeColorCodec.hex(panelAlt ?? "") ?? fallback.panelAlt,
      accent: ThemeColorCodec.hex(accent ?? "") ?? fallback.accent,
      accentAlt: ThemeColorCodec.hex(accentAlt ?? "") ?? fallback.accentAlt,
      secondary: ThemeColorCodec.hex(secondary ?? "") ?? fallback.secondary,
      highlight: ThemeColorCodec.hex(highlight ?? "") ?? fallback.highlight,
      text: ThemeColorCodec.hex(text ?? "") ?? fallback.text,
      muted: ThemeColorCodec.hex(muted ?? "") ?? fallback.muted,
      line: ThemeColorCodec.hex(line ?? "") ?? fallback.line
    )
  }
}

struct ThemePalette: Codable, Hashable {
  var mode: ThemePaletteMode
  var colors: ThemeColors
  var persistenceMode: ThemeColorsPersistenceMode = .custom
  var sourceColors: ThemeColorsMetadata? = nil

  static func automatic(for appearance: ThemeAppearance) -> ThemePalette {
    ThemePalette(
      mode: .automatic,
      colors: .defaults(for: appearance),
      persistenceMode: .auto,
      sourceColors: nil
    )
  }
}

enum ThemePalettePreset: String, CaseIterable, Identifiable {
  case rose
  case aurora
  case forest
  case paper

  var id: String { rawValue }

  var title: String {
    switch self {
    case .rose: return "珊瑚"
    case .aurora: return "极光"
    case .forest: return "森雾"
    case .paper: return "纸境"
    }
  }

  func colors(for appearance: ThemeAppearance) -> ThemeColors {
    switch self {
    case .rose:
      return ThemeColors(
        background: "#F7F1F2", panel: "#FFFDFD", panelAlt: "#F3E5E8",
        accent: "#C95765", accentAlt: "#E27A85", secondary: "#517D70",
        highlight: "#A73D4B", text: "#2C2528", muted: "#796B70", line: "#C9838B"
      )
    case .aurora:
      return ThemeColors(
        background: "#090D13", panel: "#111923", panelAlt: "#192634",
        accent: "#42CEDA", accentAlt: "#76E2E9", secondary: "#E3BC61",
        highlight: "#E46D80", text: "#EEF7F8", muted: "#96AAB0", line: "#397F89"
      )
    case .forest:
      return ThemeColors(
        background: "#0A1412", panel: "#11201D", panelAlt: "#19302B",
        accent: "#5AC7A5", accentAlt: "#82DCC0", secondary: "#D8A84D",
        highlight: "#C8668B", text: "#EFF8F4", muted: "#96AAA2", line: "#3A806C"
      )
    case .paper:
      return ThemeColors(
        background: "#F2F4F8", panel: "#FFFFFF", panelAlt: "#FFF1C4",
        accent: "#3D61C8", accentAlt: "#6581D8", secondary: "#D95A43",
        highlight: "#2B806B", text: "#252A34", muted: "#6D7480", line: "#8A9DD5"
      )
    }
  }
}

enum ThemeSurfaceMaterial: String, CaseIterable, Identifiable, Codable {
  case solid
  case glass
  case crystal

  var id: String { rawValue }
  var title: String {
    switch self {
    case .solid: return "经典"
    case .glass: return "玻璃"
    case .crystal: return "清透"
    }
  }
}

enum ThemeGlowMode: String, CaseIterable, Identifiable, Codable {
  case off
  case soft
  case vivid

  var id: String { rawValue }
  var title: String {
    switch self {
    case .off: return "关闭"
    case .soft: return "柔光"
    case .vivid: return "霓虹"
    }
  }
}

enum ThemeMotionMode: String, CaseIterable, Identifiable, Codable {
  case off
  case subtle
  case dynamic

  var id: String { rawValue }
  var title: String {
    switch self {
    case .off: return "关闭"
    case .subtle: return "柔和"
    case .dynamic: return "动态"
    }
  }
}

struct ThemeArtworkEffects: Codable, Hashable {
  var opacity: Double
  var brightness: Double
  var saturation: Double
  var blur: Double
  var scrim: Double

  static let legacy = ThemeArtworkEffects(
    opacity: 1, brightness: 1, saturation: 1, blur: 0, scrim: 0
  )

  var normalized: ThemeArtworkEffects {
    ThemeArtworkEffects(
      opacity: Self.clamp(opacity, 0...1, fallback: 1),
      brightness: Self.clamp(brightness, 0.5...1.5, fallback: 1),
      saturation: Self.clamp(saturation, 0...2, fallback: 1),
      blur: Self.clamp(blur, 0...16, fallback: 0),
      scrim: Self.clamp(scrim, 0...0.85, fallback: 0)
    )
  }

  private static func clamp(
    _ value: Double,
    _ range: ClosedRange<Double>,
    fallback: Double
  ) -> Double {
    guard value.isFinite else { return fallback }
    return min(range.upperBound, max(range.lowerBound, value))
  }
}

struct ThemeArtworkEffectsMetadata: Codable, Hashable {
  let opacity: Double?
  let brightness: Double?
  let saturation: Double?
  let blur: Double?
  let scrim: Double?

  func resolved(fallback: ThemeArtworkEffects) -> ThemeArtworkEffects {
    ThemeArtworkEffects(
      opacity: opacity ?? fallback.opacity,
      brightness: brightness ?? fallback.brightness,
      saturation: saturation ?? fallback.saturation,
      blur: blur ?? fallback.blur,
      scrim: scrim ?? fallback.scrim
    ).normalized
  }
}

extension ThemeArtworkEffects {
  private enum CodingKeys: String, CodingKey {
    case opacity, brightness, saturation, blur, scrim
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      opacity: try values.decodeIfPresent(Double.self, forKey: .opacity) ?? 1,
      brightness: try values.decodeIfPresent(Double.self, forKey: .brightness) ?? 1,
      saturation: try values.decodeIfPresent(Double.self, forKey: .saturation) ?? 1,
      blur: try values.decodeIfPresent(Double.self, forKey: .blur) ?? 0,
      scrim: try values.decodeIfPresent(Double.self, forKey: .scrim) ?? 0
    )
  }
}

struct ThemeSurfaceEffects: Codable, Hashable {
  var material: ThemeSurfaceMaterial
  var opacity: Double
  var blur: Double
  var border: Double
  var cornerRadius: Double
  var shadow: Double

  var normalized: ThemeSurfaceEffects {
    ThemeSurfaceEffects(
      material: material,
      opacity: normalize(opacity, 0.35...1, fallback: 0.8),
      blur: normalize(blur, 0...30, fallback: 16),
      border: normalize(border, 0...1, fallback: 0.5),
      cornerRadius: normalize(cornerRadius, 8...20, fallback: 12),
      shadow: normalize(shadow, 0...1, fallback: 0.5)
    )
  }
}

extension ThemeSurfaceEffects {
  private enum CodingKeys: String, CodingKey {
    case material, opacity, blur, border, cornerRadius, shadow
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      material: try values.decodeIfPresent(ThemeSurfaceMaterial.self, forKey: .material) ?? .glass,
      opacity: try values.decodeIfPresent(Double.self, forKey: .opacity) ?? 0.8,
      blur: try values.decodeIfPresent(Double.self, forKey: .blur) ?? 16,
      border: try values.decodeIfPresent(Double.self, forKey: .border) ?? 0.5,
      cornerRadius: try values.decodeIfPresent(Double.self, forKey: .cornerRadius) ?? 12,
      shadow: try values.decodeIfPresent(Double.self, forKey: .shadow) ?? 0.5
    )
  }
}

struct ThemeGlowEffects: Codable, Hashable {
  var mode: ThemeGlowMode
  var intensity: Double

  var normalized: ThemeGlowEffects {
    ThemeGlowEffects(mode: mode, intensity: normalize(intensity, 0...1, fallback: 0.5))
  }
}

extension ThemeGlowEffects {
  private enum CodingKeys: String, CodingKey { case mode, intensity }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      mode: try values.decodeIfPresent(ThemeGlowMode.self, forKey: .mode) ?? .off,
      intensity: try values.decodeIfPresent(Double.self, forKey: .intensity) ?? 0.5
    )
  }
}

struct ThemeMotionEffects: Codable, Hashable {
  var mode: ThemeMotionMode
  var intensity: Double

  var normalized: ThemeMotionEffects {
    ThemeMotionEffects(mode: mode, intensity: normalize(intensity, 0...1, fallback: 0.5))
  }
}

extension ThemeMotionEffects {
  private enum CodingKeys: String, CodingKey { case mode, intensity }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      mode: try values.decodeIfPresent(ThemeMotionMode.self, forKey: .mode) ?? .off,
      intensity: try values.decodeIfPresent(Double.self, forKey: .intensity) ?? 0.5
    )
  }
}

struct ThemeEffects: Codable, Hashable {
  var artwork: ThemeArtworkEffects
  var surface: ThemeSurfaceEffects
  var glow: ThemeGlowEffects
  var motion: ThemeMotionEffects

  static let legacy = ThemeEffects(
    artwork: .legacy,
    surface: ThemeSurfaceEffects(
      material: .solid, opacity: 1, blur: 0, border: 0.3, cornerRadius: 12, shadow: 0.25
    ),
    glow: ThemeGlowEffects(mode: .off, intensity: 0),
    motion: ThemeMotionEffects(mode: .off, intensity: 0)
  )

  static let explicitDefaults = ThemeEffects(
    artwork: .legacy,
    surface: ThemeSurfaceEffects(
      material: .glass, opacity: 0.8, blur: 16, border: 0.5, cornerRadius: 12, shadow: 0.5
    ),
    glow: ThemeGlowEffects(mode: .off, intensity: 0.5),
    motion: ThemeMotionEffects(mode: .off, intensity: 0.5)
  )

  static let studioDefault = ThemeEffectsPreset.glass.effects ?? .legacy

  var normalized: ThemeEffects {
    ThemeEffects(
      artwork: artwork.normalized,
      surface: surface.normalized,
      glow: glow.normalized,
      motion: motion.normalized
    )
  }
}

extension ThemeEffects {
  private enum CodingKeys: String, CodingKey { case artwork, surface, glow, motion }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      artwork: try values.decodeIfPresent(ThemeArtworkEffects.self, forKey: .artwork) ?? .legacy,
      surface: try values.decodeIfPresent(ThemeSurfaceEffects.self, forKey: .surface) ?? ThemeEffects.explicitDefaults.surface,
      glow: try values.decodeIfPresent(ThemeGlowEffects.self, forKey: .glow) ?? ThemeEffects.explicitDefaults.glow,
      motion: try values.decodeIfPresent(ThemeMotionEffects.self, forKey: .motion) ?? ThemeEffects.explicitDefaults.motion
    )
  }
}

enum ThemeEffectsPreset: String, CaseIterable, Identifiable {
  case classic
  case clear
  case glass
  case neon

  var id: String { rawValue }
  var title: String {
    switch self {
    case .classic: return "经典"
    case .clear: return "清透"
    case .glass: return "玻璃"
    case .neon: return "霓虹"
    }
  }

  var effects: ThemeEffects? {
    switch self {
    case .classic:
      // Omitting the field is the only exact representation of the existing
      // Paletide CSS defaults. Do not guess those defaults in theme.json.
      return nil
    case .clear:
      return ThemeEffects(
        artwork: ThemeArtworkEffects(opacity: 0.92, brightness: 1.04, saturation: 1.08, blur: 0, scrim: 0.08),
        surface: ThemeSurfaceEffects(material: .crystal, opacity: 0.72, blur: 10, border: 0.55, cornerRadius: 12, shadow: 0.2),
        glow: ThemeGlowEffects(mode: .soft, intensity: 0.25),
        motion: ThemeMotionEffects(mode: .off, intensity: 0)
      )
    case .glass:
      return ThemeEffects(
        artwork: ThemeArtworkEffects(opacity: 0.94, brightness: 0.96, saturation: 1.05, blur: 0, scrim: 0.14),
        surface: ThemeSurfaceEffects(material: .glass, opacity: 0.72, blur: 18, border: 0.5, cornerRadius: 14, shadow: 0.45),
        glow: ThemeGlowEffects(mode: .soft, intensity: 0.45),
        motion: ThemeMotionEffects(mode: .subtle, intensity: 0.35)
      )
    case .neon:
      return ThemeEffects(
        artwork: ThemeArtworkEffects(opacity: 1, brightness: 0.9, saturation: 1.28, blur: 0, scrim: 0.18),
        surface: ThemeSurfaceEffects(material: .glass, opacity: 0.62, blur: 22, border: 0.8, cornerRadius: 14, shadow: 0.7),
        glow: ThemeGlowEffects(mode: .vivid, intensity: 0.82),
        motion: ThemeMotionEffects(mode: .dynamic, intensity: 0.62)
      )
    }
  }
}

private func normalize(
  _ value: Double,
  _ range: ClosedRange<Double>,
  fallback: Double
) -> Double {
  guard value.isFinite else { return fallback }
  return min(range.upperBound, max(range.lowerBound, value))
}

enum ThemeColorCodec {
  static func hex(_ raw: String) -> String? {
    let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if value.hasPrefix("#") {
      let digits = String(value.dropFirst())
      if digits.count == 6, Int(digits, radix: 16) != nil {
        return "#\(digits.uppercased())"
      }
      let hexadecimal = CharacterSet(charactersIn: "0123456789abcdefABCDEF")
      if digits.count == 3, digits.unicodeScalars.allSatisfy(hexadecimal.contains) {
        return "#" + digits.map { "\($0)\($0)" }.joined().uppercased()
      }
      return nil
    }

    let lower = value.lowercased()
    guard (lower.hasPrefix("rgb(") || lower.hasPrefix("rgba(")),
      let open = lower.firstIndex(of: "("), let close = lower.lastIndex(of: ")"), open < close
    else { return nil }
    let channels = lower[lower.index(after: open)..<close]
      .split(separator: ",", omittingEmptySubsequences: false)
    guard channels.count == 3 || channels.count == 4 else { return nil }
    let rgb = channels.prefix(3).compactMap { part -> Int? in
      let trimmed = part.trimmingCharacters(in: .whitespacesAndNewlines)
      guard let value = Double(trimmed), value.isFinite, value >= 0, value <= 255 else { return nil }
      return Int(value.rounded())
    }
    guard rgb.count == 3 else { return nil }
    return String(format: "#%02X%02X%02X", rgb[0], rgb[1], rgb[2])
  }

  static func components(_ raw: String) -> (red: Double, green: Double, blue: Double)? {
    guard let normalized = hex(raw) else { return nil }
    let digits = String(normalized.dropFirst())
    guard let value = Int(digits, radix: 16) else { return nil }
    return (
      Double((value >> 16) & 0xFF) / 255,
      Double((value >> 8) & 0xFF) / 255,
      Double(value & 0xFF) / 255
    )
  }

  static func contrastRatio(_ foreground: String, _ background: String) -> Double {
    guard let foreground = components(foreground), let background = components(background) else { return 1 }
    func luminance(_ color: (red: Double, green: Double, blue: Double)) -> Double {
      func linear(_ channel: Double) -> Double {
        channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
      }
      return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
    }
    let first = luminance(foreground)
    let second = luminance(background)
    return (max(first, second) + 0.05) / (min(first, second) + 0.05)
  }

  static func accessibleTextColor(for backgrounds: [String]) -> String {
    let dark = backgrounds.map { contrastRatio("#111111", $0) }.min() ?? 1
    let light = backgrounds.map { contrastRatio("#FFFFFF", $0) }.min() ?? 1
    return light > dark ? "#FFFFFF" : "#111111"
  }

  static func prefersDark(text: String, background: String) -> Bool {
    guard let background = components(background) else { return false }
    return (background.red * 0.2126 + background.green * 0.7152 + background.blue * 0.0722) < 0.5
      || contrastRatio(text, "#FFFFFF") > contrastRatio(text, "#111111")
  }

  static func clampUnit(_ value: Double) -> Double {
    guard value.isFinite else { return 0.5 }
    return min(1, max(0, value))
  }
}

struct ThemeContrastAssessment: Equatable {
  let backgroundRatio: Double
  let panelRatio: Double

  init(colors: ThemeColors) {
    let colors = colors.normalized
    backgroundRatio = ThemeColorCodec.contrastRatio(colors.text, colors.background)
    panelRatio = ThemeColorCodec.contrastRatio(colors.text, colors.panel)
  }

  var passes: Bool { backgroundRatio >= 4.5 && panelRatio >= 4.5 }
  var minimumRatio: Double { min(backgroundRatio, panelRatio) }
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
  let effects: ThemeArtworkEffectsMetadata?
}

struct ThemeCompositionSourceArtworkMetadata: Codable, Hashable {
  let image: String
  let focusX: Double?
  let focusY: Double?
  let zoom: Double?
  let effects: ThemeArtworkEffectsMetadata?
}

extension ThemeCompositionSourceArtworkMetadata {
  private enum CodingKeys: String, CodingKey {
    case image, focusX, focusY, zoom, effects
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    image = try values.decode(String.self, forKey: .image)
    focusX = try values.decodeIfPresent(Double.self, forKey: .focusX).map(ThemeColorCodec.clampUnit)
    focusY = try values.decodeIfPresent(Double.self, forKey: .focusY).map(ThemeColorCodec.clampUnit)
    zoom = try values.decodeIfPresent(Double.self, forKey: .zoom).map(ThemeArtworkZoom.clamp)
    effects = try values.decodeIfPresent(ThemeArtworkEffectsMetadata.self, forKey: .effects)
  }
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

enum ThemeKind: String, Codable, Hashable {
  case standard
  case composition
}

enum ThemeCompositionTemplate: String, CaseIterable, Identifiable, Codable, Hashable {
  case blank
  case portraitPoster
  case neonStage
  case paperJournal

  var id: String { rawValue }

  var title: String {
    switch self {
    case .blank: return "空白画布"
    case .portraitPoster: return "人物海报"
    case .neonStage: return "霓虹舞台"
    case .paperJournal: return "纸艺手账"
    }
  }

  var detail: String {
    switch self {
    case .blank: return "从空白图层开始自由构图。"
    case .portraitPoster: return "适合人物、标题和柔和海报氛围。"
    case .neonStage: return "高饱和光色和霓虹舞台构图。"
    case .paperJournal: return "低饱和纸张、描边和手账式层次。"
    }
  }

  var defaultThemeName: String {
    switch self {
    case .blank: return "我的设计师主题"
    case .portraitPoster: return "人物海报"
    case .neonStage: return "霓虹舞台"
    case .paperJournal: return "纸艺手账"
    }
  }

  var symbol: String {
    switch self {
    case .blank: return "square.dashed"
    case .portraitPoster: return "person.crop.rectangle"
    case .neonStage: return "sparkles"
    case .paperJournal: return "note.text"
    }
  }
}

enum ThemeLayoutVariant: String, CaseIterable, Identifiable, Codable, Hashable {
  case wide
  case compact

  var id: String { rawValue }
  var title: String { self == .wide ? "宽屏" : "紧凑" }
}

enum ThemeLayerType: String, CaseIterable, Identifiable, Codable, Hashable {
  case image
  case text
  case shape

  var id: String { rawValue }

  var title: String {
    switch self {
    case .image: return "图片"
    case .text: return "装饰文字"
    case .shape: return "形状"
    }
  }
}

enum ThemeLayerRegion: String, CaseIterable, Identifiable, Codable, Hashable {
  case homeBackground
  case homeHero
  case suggestionCards
  case composer
  case sidebar
  case homeHeaderBadge
  case composerCornerDecal
  case taskBackground

  var id: String { rawValue }

  var title: String {
    switch self {
    case .homeBackground: return "首页背景"
    case .homeHero: return "首页主视觉"
    case .suggestionCards: return "建议卡"
    case .composer: return "输入区"
    case .sidebar: return "侧边栏"
    case .homeHeaderBadge: return "顶部装饰"
    case .composerCornerDecal: return "输入区角贴"
    case .taskBackground: return "任务页画面"
    }
  }

  var supportsTransparency: Bool {
    self == .homeHeaderBadge || self == .composerCornerDecal
  }

  var supportsDedicatedBackground: Bool {
    switch self {
    case .homeBackground, .homeHero, .suggestionCards, .composer, .sidebar:
      return true
    case .homeHeaderBadge, .composerCornerDecal, .taskBackground:
      return false
    }
  }

  var requiresVisibleLayerForOutput: Bool {
    switch self {
    case .suggestionCards, .composer, .sidebar, .homeHeaderBadge, .composerCornerDecal,
      .taskBackground:
      return true
    case .homeBackground, .homeHero:
      return false
    }
  }
}

enum ThemeLayerFont: String, CaseIterable, Identifiable, Codable, Hashable {
  case sans
  case rounded
  case serif
  case mono

  var id: String { rawValue }

  var title: String {
    switch self {
    case .sans: return "无衬线"
    case .rounded: return "圆体"
    case .serif: return "衬线"
    case .mono: return "等宽"
    }
  }
}

enum ThemeLayerBlendMode: String, CaseIterable, Identifiable, Codable, Hashable {
  case normal
  case multiply
  case screen
  case overlay

  var id: String { rawValue }
}

enum ThemeLayerTextAlignment: String, CaseIterable, Identifiable, Codable, Hashable {
  case left
  case center
  case right

  var id: String { rawValue }
}

enum ThemeLayerShape: String, CaseIterable, Identifiable, Codable, Hashable {
  case rectangle
  case ellipse
  case line

  var id: String { rawValue }
}

enum ThemeDecorationMotion: String, CaseIterable, Identifiable, Codable, Hashable {
  case off
  case float
  case pulse

  var id: String { rawValue }
}

struct ThemeLayerCrop: Codable, Hashable {
  var x: Double
  var y: Double
  var width: Double
  var height: Double

  init(x: Double = 0, y: Double = 0, width: Double = 1, height: Double = 1) {
    let x = ThemeCompositionBounds.clamp(x, 0...0.99, fallback: 0)
    let y = ThemeCompositionBounds.clamp(y, 0...0.99, fallback: 0)
    self.x = x
    self.y = y
    self.width = ThemeCompositionBounds.clamp(width, 0.01...(1 - x), fallback: 1 - x)
    self.height = ThemeCompositionBounds.clamp(height, 0.01...(1 - y), fallback: 1 - y)
  }

  var normalized: ThemeLayerCrop {
    ThemeLayerCrop(x: x, y: y, width: width, height: height)
  }
}

struct ThemeLayerGeometry: Codable, Hashable {
  var x: Double
  var y: Double
  var width: Double
  var height: Double
  var rotation: Double
  var hidden: Bool
  var crop: ThemeLayerCrop?

  init(
    x: Double = 0,
    y: Double = 0,
    width: Double = 1,
    height: Double = 1,
    rotation: Double = 0,
    hidden: Bool = false,
    crop: ThemeLayerCrop? = nil
  ) {
    self.x = ThemeCompositionBounds.clamp(x, -0.5...1.5, fallback: 0)
    self.y = ThemeCompositionBounds.clamp(y, -0.5...1.5, fallback: 0)
    self.width = ThemeCompositionBounds.clamp(width, 0.001...2, fallback: 1)
    self.height = ThemeCompositionBounds.clamp(height, 0.001...2, fallback: 1)
    self.rotation = ThemeCompositionBounds.clamp(rotation, -180...180, fallback: 0)
    self.hidden = hidden
    self.crop = crop?.normalized
  }

  var normalized: ThemeLayerGeometry {
    ThemeLayerGeometry(
      x: x,
      y: y,
      width: width,
      height: height,
      rotation: rotation,
      hidden: hidden,
      crop: crop
    )
  }

  func derived(for variant: ThemeLayoutVariant) -> ThemeLayerGeometry {
    guard variant == .compact else { return normalized }
    return ThemeLayerGeometry(
      x: x,
      y: y,
      width: width,
      height: height,
      rotation: rotation,
      hidden: hidden,
      crop: crop
    )
  }
}

extension ThemeLayerGeometry {
  private enum CodingKeys: String, CodingKey {
    case x, y, width, height, rotation, hidden, crop
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      x: try values.decode(Double.self, forKey: .x),
      y: try values.decode(Double.self, forKey: .y),
      width: try values.decode(Double.self, forKey: .width),
      height: try values.decode(Double.self, forKey: .height),
      rotation: try values.decodeIfPresent(Double.self, forKey: .rotation) ?? 0,
      hidden: try values.decodeIfPresent(Bool.self, forKey: .hidden) ?? false,
      crop: try values.decodeIfPresent(ThemeLayerCrop.self, forKey: .crop)
    )
  }
}

struct ThemeLayer: Codable, Hashable, Identifiable {
  var id: String
  var type: ThemeLayerType
  var region: ThemeLayerRegion
  var wide: ThemeLayerGeometry
  var compact: ThemeLayerGeometry
  var visible: Bool
  var locked: Bool
  var opacity: Double
  var blend: ThemeLayerBlendMode
  var shadow: Double
  var isBackground: Bool
  var asset: String?
  var text: String?
  var font: ThemeLayerFont?
  var color: String?
  var fontSize: Double?
  var alignment: ThemeLayerTextAlignment?
  var shape: ThemeLayerShape?
  var fill: String?
  var stroke: String?
  var strokeWidth: Double?

  init(
    id: String = ThemeLayer.makeID(),
    type: ThemeLayerType,
    region: ThemeLayerRegion,
    wide: ThemeLayerGeometry = ThemeLayerGeometry(),
    compact: ThemeLayerGeometry? = nil,
    visible: Bool = true,
    locked: Bool = false,
    opacity: Double = 1,
    blend: ThemeLayerBlendMode = .normal,
    shadow: Double = 0,
    isBackground: Bool = false,
    asset: String? = nil,
    text: String? = nil,
    font: ThemeLayerFont? = nil,
    color: String? = nil,
    fontSize: Double? = nil,
    alignment: ThemeLayerTextAlignment? = nil,
    shape: ThemeLayerShape? = nil,
    fill: String? = nil,
    stroke: String? = nil,
    strokeWidth: Double? = nil
  ) {
    self.id = ThemeCompositionBounds.normalizedID(id)
    self.type = type
    self.region = region
    self.wide = wide.normalized
    self.compact = (compact ?? wide.derived(for: .compact)).normalized
    self.visible = visible
    self.locked = locked
    self.opacity = ThemeCompositionBounds.clamp(opacity, 0...1, fallback: 1)
    self.blend = blend
    self.shadow = ThemeCompositionBounds.clamp(shadow, 0...1, fallback: 0)
    self.isBackground = isBackground && type == .image && region.supportsDedicatedBackground
    self.asset = asset.map(ThemeCompositionBounds.normalizedAsset)
    self.text = text.map { ThemeCompositionBounds.singleLine($0, maximum: 160) }
    self.font = font
    self.color = color.flatMap(ThemeColorCodec.hex)
    self.fontSize = fontSize.map {
      ThemeCompositionBounds.clamp($0, 0.01...0.5, fallback: 0.08)
    }
    self.alignment = alignment
    self.shape = shape
    self.fill = fill.flatMap(ThemeColorCodec.hex)
    self.stroke = stroke.flatMap(ThemeColorCodec.hex)
    self.strokeWidth = strokeWidth.map {
      ThemeCompositionBounds.clamp($0, 0...0.1, fallback: 0)
    }
    normalizeConditionalFields()
  }

  var normalized: ThemeLayer {
    ThemeLayer(
      id: id,
      type: type,
      region: region,
      wide: wide,
      compact: compact,
      visible: visible,
      locked: locked,
      opacity: opacity,
      blend: blend,
      shadow: shadow,
      isBackground: isBackground,
      asset: asset,
      text: text,
      font: font,
      color: color,
      fontSize: fontSize,
      alignment: alignment,
      shape: shape,
      fill: fill,
      stroke: stroke,
      strokeWidth: strokeWidth
    )
  }

  var displayName: String {
    if isBackground { return "\(region.title)背景" }
    switch type {
    case .image: return "\(region.title) 图片"
    case .text: return text?.isEmpty == false ? text! : "装饰文字"
    case .shape: return "\(region.title) 形状"
    }
  }

  mutating func resolveAsset(relativeTo rootURL: URL) {
    guard type == .image, let asset, !asset.hasPrefix("/") else { return }
    self.asset = rootURL.appendingPathComponent(asset).standardizedFileURL.path
  }

  static func image(
    assetURL: URL,
    region: ThemeLayerRegion,
    isBackground: Bool = false,
    wide: ThemeLayerGeometry = ThemeLayerGeometry(),
    compact: ThemeLayerGeometry? = nil
  ) -> ThemeLayer {
    ThemeLayer(
      type: .image,
      region: region,
      wide: wide,
      compact: compact,
      isBackground: isBackground,
      asset: assetURL.standardizedFileURL.path
    )
  }

  static func text(
    _ text: String,
    region: ThemeLayerRegion,
    color: String,
    font: ThemeLayerFont = .sans,
    fontSize: Double = 0.08,
    wide: ThemeLayerGeometry,
    compact: ThemeLayerGeometry? = nil
  ) -> ThemeLayer {
    ThemeLayer(
      type: .text,
      region: region,
      wide: wide,
      compact: compact,
      text: text,
      font: font,
      color: color,
      fontSize: fontSize,
      alignment: .left
    )
  }

  static func shape(
    _ shape: ThemeLayerShape,
    region: ThemeLayerRegion,
    fill: String? = nil,
    stroke: String? = nil,
    strokeWidth: Double = 0,
    wide: ThemeLayerGeometry,
    compact: ThemeLayerGeometry? = nil
  ) -> ThemeLayer {
    ThemeLayer(
      type: .shape,
      region: region,
      wide: wide,
      compact: compact,
      shape: shape,
      fill: fill,
      stroke: stroke,
      strokeWidth: strokeWidth
    )
  }

  static func makeID() -> String {
    "layer-\(UUID().uuidString.lowercased())"
  }

  private mutating func normalizeConditionalFields() {
    switch type {
    case .image:
      text = nil
      font = nil
      color = nil
      fontSize = nil
      alignment = nil
      shape = nil
      fill = nil
      stroke = nil
      strokeWidth = nil
    case .text:
      isBackground = false
      asset = nil
      text = ThemeCompositionBounds.singleLine(text ?? "Text", maximum: 160)
      if text?.isEmpty == true { text = "Text" }
      font = font ?? .sans
      color = ThemeColorCodec.hex(color ?? "") ?? "#20252B"
      fontSize = ThemeCompositionBounds.clamp(fontSize ?? 0.08, 0.01...0.5, fallback: 0.08)
      alignment = alignment ?? .left
      shape = nil
      fill = nil
      stroke = nil
      strokeWidth = nil
    case .shape:
      isBackground = false
      asset = nil
      text = nil
      font = nil
      color = nil
      fontSize = nil
      alignment = nil
      shape = shape ?? .rectangle
      if shape == .line {
        fill = nil
        stroke = ThemeColorCodec.hex(stroke ?? "") ?? "#20252B"
      } else if fill == nil && stroke == nil {
        fill = "#FFFFFF"
      }
      strokeWidth = ThemeCompositionBounds.clamp(
        strokeWidth ?? (stroke == nil ? 0 : 0.01),
        0...0.1,
        fallback: 0
      )
    }
  }
}

extension ThemeLayer {
  private enum CodingKeys: String, CodingKey {
    case id, type, region, wide, compact, visible, locked, opacity, blend, shadow
    case isBackground = "background"
    case asset, text, font, color, fontSize, alignment, shape, fill, stroke, strokeWidth
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      id: try values.decode(String.self, forKey: .id),
      type: try values.decode(ThemeLayerType.self, forKey: .type),
      region: try values.decode(ThemeLayerRegion.self, forKey: .region),
      wide: try values.decode(ThemeLayerGeometry.self, forKey: .wide),
      compact: try values.decode(ThemeLayerGeometry.self, forKey: .compact),
      visible: try values.decodeIfPresent(Bool.self, forKey: .visible) ?? true,
      locked: try values.decodeIfPresent(Bool.self, forKey: .locked) ?? false,
      opacity: try values.decodeIfPresent(Double.self, forKey: .opacity) ?? 1,
      blend: try values.decodeIfPresent(ThemeLayerBlendMode.self, forKey: .blend) ?? .normal,
      shadow: try values.decodeIfPresent(Double.self, forKey: .shadow) ?? 0,
      isBackground: try values.decodeIfPresent(Bool.self, forKey: .isBackground) ?? false,
      asset: try values.decodeIfPresent(String.self, forKey: .asset),
      text: try values.decodeIfPresent(String.self, forKey: .text),
      font: try values.decodeIfPresent(ThemeLayerFont.self, forKey: .font),
      color: try values.decodeIfPresent(String.self, forKey: .color),
      fontSize: try values.decodeIfPresent(Double.self, forKey: .fontSize),
      alignment: try values.decodeIfPresent(ThemeLayerTextAlignment.self, forKey: .alignment),
      shape: try values.decodeIfPresent(ThemeLayerShape.self, forKey: .shape),
      fill: try values.decodeIfPresent(String.self, forKey: .fill),
      stroke: try values.decodeIfPresent(String.self, forKey: .stroke),
      strokeWidth: try values.decodeIfPresent(Double.self, forKey: .strokeWidth)
    )
  }

  func encode(to encoder: Encoder) throws {
    let layer = normalized
    var values = encoder.container(keyedBy: CodingKeys.self)
    try values.encode(layer.id, forKey: .id)
    try values.encode(layer.type, forKey: .type)
    try values.encode(layer.region, forKey: .region)
    try values.encode(layer.wide, forKey: .wide)
    try values.encode(layer.compact, forKey: .compact)
    if !layer.visible { try values.encode(false, forKey: .visible) }
    if layer.locked { try values.encode(true, forKey: .locked) }
    if layer.opacity != 1 { try values.encode(layer.opacity, forKey: .opacity) }
    if layer.blend != .normal { try values.encode(layer.blend, forKey: .blend) }
    if layer.shadow != 0 { try values.encode(layer.shadow, forKey: .shadow) }
    if layer.isBackground { try values.encode(true, forKey: .isBackground) }
    switch layer.type {
    case .image:
      try values.encodeIfPresent(layer.asset, forKey: .asset)
    case .text:
      try values.encode(layer.text, forKey: .text)
      try values.encode(layer.font, forKey: .font)
      try values.encode(layer.color, forKey: .color)
      if layer.fontSize != 0.08 { try values.encode(layer.fontSize, forKey: .fontSize) }
      if layer.alignment != .left { try values.encode(layer.alignment, forKey: .alignment) }
    case .shape:
      try values.encode(layer.shape, forKey: .shape)
      try values.encodeIfPresent(layer.fill, forKey: .fill)
      try values.encodeIfPresent(layer.stroke, forKey: .stroke)
      if layer.strokeWidth != 0 { try values.encode(layer.strokeWidth, forKey: .strokeWidth) }
    }
  }
}

struct ThemeComposition: Codable, Hashable {
  static let maximumLayerCount = 20
  static let maximumImageAssetCount = 12

  var template: ThemeCompositionTemplate
  var layers: [ThemeLayer]
  // `nil` is retained for early v2 themes whose `taskMode: off` hid the whole
  // baked task surface. New themes opt into hiding only their source background.
  var taskBackgroundHidden: Bool?

  init(
    template: ThemeCompositionTemplate,
    layers: [ThemeLayer] = [],
    taskBackgroundHidden: Bool? = false
  ) {
    self.template = template
    self.layers = layers
    self.taskBackgroundHidden = taskBackgroundHidden
    self = normalized
  }

  var normalized: ThemeComposition {
    var ids = Set<String>()
    var imageAssets = Set<String>()
    var output: [ThemeLayer] = []
    for (index, source) in layers.prefix(Self.maximumLayerCount).enumerated() {
      var layer = source.normalized
      if ids.contains(layer.id) {
        layer.id = "layer-\(index + 1)"
      }
      while ids.contains(layer.id) { layer.id += "-copy" }
      if layer.type == .image, let asset = layer.asset {
        if !imageAssets.contains(asset), imageAssets.count >= Self.maximumImageAssetCount {
          continue
        }
        imageAssets.insert(asset)
      }
      ids.insert(layer.id)
      output.append(layer)
    }
    var value = self
    value.layers = output
    return value
  }

  var isWithinLimits: Bool {
    layers.count <= Self.maximumLayerCount
      && Set(layers.map(\.id)).count == layers.count
      && Set(layers.compactMap { $0.type == .image ? $0.asset : nil }).count
        <= Self.maximumImageAssetCount
  }

  func layer(id: String) -> ThemeLayer? { layers.first { $0.id == id } }

  func backgroundLayer(for region: ThemeLayerRegion) -> ThemeLayer? {
    layers.first { $0.region == region && $0.isBackground }
  }

  mutating func setBackground(_ assetURL: URL, for region: ThemeLayerRegion) -> Bool {
    guard region.supportsDedicatedBackground else { return false }
    if let index = layers.firstIndex(where: { $0.region == region && $0.isBackground }) {
      let asset = assetURL.standardizedFileURL.path
      let retainedAssets = Set(layers.enumerated().compactMap { layerIndex, layer in
        layerIndex == index || layer.type != .image ? nil : layer.asset
      })
      guard retainedAssets.contains(asset)
        || retainedAssets.count < Self.maximumImageAssetCount
      else { return false }
      layers[index].asset = asset
      layers[index].visible = true
      layers[index].wide = ThemeLayerGeometry()
      layers[index].compact = ThemeLayerGeometry()
      return true
    }
    return add(.image(
      assetURL: assetURL,
      region: region,
      isBackground: true,
      wide: ThemeLayerGeometry(),
      compact: ThemeLayerGeometry()
    ))
  }

  mutating func removeBackground(for region: ThemeLayerRegion) {
    layers.removeAll { $0.region == region && $0.isBackground }
  }

  mutating func promoteLegacyBackgrounds() {
    for region in [ThemeLayerRegion.homeBackground, .homeHero] {
      guard backgroundLayer(for: region) == nil,
        let index = layers.firstIndex(where: { layer in
          guard layer.type == .image, layer.region == region else { return false }
          let geometry = layer.wide
          return abs(geometry.x) < 0.001 && abs(geometry.y) < 0.001
            && abs(geometry.width - 1) < 0.001 && abs(geometry.height - 1) < 0.001
        })
      else { continue }
      layers[index].isBackground = true
    }
  }

  mutating func add(_ layer: ThemeLayer) -> Bool {
    guard layers.count < Self.maximumLayerCount else { return false }
    if layer.type == .image, let asset = layer.asset {
      let assets = Set(layers.compactMap { $0.type == .image ? $0.asset : nil })
      guard assets.contains(asset) || assets.count < Self.maximumImageAssetCount else { return false }
    }
    var candidate = layer.normalized
    while layers.contains(where: { $0.id == candidate.id }) { candidate.id = Self.uniqueLayerID() }
    layers.append(candidate)
    return true
  }

  mutating func update(_ layer: ThemeLayer) {
    guard let index = layers.firstIndex(where: { $0.id == layer.id }) else { return }
    layers[index] = layer.normalized
    self = normalized
  }

  mutating func remove(id: String) {
    layers.removeAll { $0.id == id }
  }

  mutating func move(id: String, to destination: Int) {
    guard let source = layers.firstIndex(where: { $0.id == id }) else { return }
    let layer = layers.remove(at: source)
    layers.insert(layer, at: min(max(0, destination), layers.count))
  }

  @discardableResult
  mutating func duplicate(id: String) -> String? {
    guard let index = layers.firstIndex(where: { $0.id == id }),
      layers.count < Self.maximumLayerCount
    else { return nil }
    var copy = layers[index]
    copy.id = Self.uniqueLayerID()
    copy.isBackground = false
    copy.wide.x = ThemeCompositionBounds.clamp(copy.wide.x + 0.02, -0.5...1.5, fallback: 0)
    copy.wide.y = ThemeCompositionBounds.clamp(copy.wide.y + 0.02, -0.5...1.5, fallback: 0)
    copy.compact.x = ThemeCompositionBounds.clamp(copy.compact.x + 0.02, -0.5...1.5, fallback: 0)
    copy.compact.y = ThemeCompositionBounds.clamp(copy.compact.y + 0.02, -0.5...1.5, fallback: 0)
    layers.insert(copy, at: index + 1)
    return copy.id
  }

  mutating func resolveAssets(relativeTo rootURL: URL) {
    for index in layers.indices { layers[index].resolveAsset(relativeTo: rootURL) }
  }

  static func skeleton(_ template: ThemeCompositionTemplate) -> ThemeComposition {
    switch template {
    case .blank:
      return ThemeComposition(template: template)
    case .portraitPoster:
      return ThemeComposition(template: template, layers: [
        .shape(
          .rectangle,
          region: .homeHero,
          fill: "#F5DDE3",
          wide: ThemeLayerGeometry()
        ),
        .text(
          "YOUR STORY",
          region: .homeHero,
          color: "#7A2F45",
          font: .serif,
          fontSize: 0.10,
          wide: ThemeLayerGeometry(x: 0.175, y: 0.28, width: 0.325, height: 0.24),
          compact: ThemeLayerGeometry(x: 0.144, y: 0.28, width: 0.356, height: 0.24)
        ),
      ])
    case .neonStage:
      return ThemeComposition(template: template, layers: [
        .shape(
          .rectangle,
          region: .homeBackground,
          fill: "#11114B",
          wide: ThemeLayerGeometry()
        ),
        .shape(
          .ellipse,
          region: .homeHero,
          fill: "#8A4DFF",
          wide: ThemeLayerGeometry(x: 0.562, y: -0.20, width: 0.402, height: 1.30),
          compact: ThemeLayerGeometry(x: 0.568, y: -0.20, width: 0.441, height: 1.30)
        ),
        .text(
          "CREATE BRILLIANTLY",
          region: .homeHero,
          color: "#FFFFFF",
          font: .rounded,
          fontSize: 0.08,
          wide: ThemeLayerGeometry(x: 0.168, y: 0.30, width: 0.433, height: 0.24),
          compact: ThemeLayerGeometry(x: 0.135, y: 0.30, width: 0.475, height: 0.24)
        ),
      ])
    case .paperJournal:
      return ThemeComposition(template: template, layers: [
        .shape(
          .rectangle,
          region: .homeBackground,
          fill: "#F3F0E5",
          wide: ThemeLayerGeometry()
        ),
        .shape(
          .rectangle,
          region: .homeHero,
          fill: "#FFFDF5",
          stroke: "#92996D",
          strokeWidth: 0.008,
          wide: ThemeLayerGeometry(x: 0.144, y: 0.07, width: 0.711, height: 0.86, rotation: -1.2),
          compact: ThemeLayerGeometry(x: 0.110, y: 0.07, width: 0.781, height: 0.86, rotation: -1.2)
        ),
        .text(
          "NOTES & IDEAS",
          region: .homeHero,
          color: "#626A43",
          font: .serif,
          fontSize: 0.075,
          wide: ThemeLayerGeometry(x: 0.183, y: 0.29, width: 0.371, height: 0.22),
          compact: ThemeLayerGeometry(x: 0.152, y: 0.29, width: 0.407, height: 0.22)
        ),
      ])
    }
  }

  private static func uniqueLayerID() -> String { ThemeLayer.makeID() }
}

struct ThemeComponentStyle: Codable, Hashable {
  var surface: ThemeSurfaceEffects
  var glow: ThemeGlowEffects

  static let standard = ThemeComponentStyle(
    surface: ThemeEffects.explicitDefaults.surface,
    glow: ThemeEffects.explicitDefaults.glow
  )

  var normalized: ThemeComponentStyle {
    ThemeComponentStyle(surface: surface.normalized, glow: glow.normalized)
  }
}

struct ThemeComponentLayout: Codable, Hashable {
  var heroHeight: Double
  var contentWidth: Double
  var outerMargin: Double
  var cardGap: Double
  var cardOverlap: Double

  static let standard = ThemeComponentLayout(
    heroHeight: 360,
    contentWidth: 1120,
    outerMargin: 32,
    cardGap: 16,
    cardOverlap: 0
  )

  var normalized: ThemeComponentLayout {
    ThemeComponentLayout(
      heroHeight: ThemeCompositionBounds.clamp(heroHeight, 260...520, fallback: 360),
      contentWidth: ThemeCompositionBounds.clamp(contentWidth, 840...1320, fallback: 1120),
      outerMargin: ThemeCompositionBounds.clamp(outerMargin, 16...48, fallback: 32),
      cardGap: ThemeCompositionBounds.clamp(cardGap, 8...24, fallback: 16),
      cardOverlap: ThemeCompositionBounds.clamp(cardOverlap, 0...96, fallback: 0)
    )
  }

  func previewContentWidth(availableWidth: Double) -> Double {
    let availableWidth = max(0, availableWidth.isFinite ? availableWidth : 0)
    let ratio = normalized.contentWidth / 1_320
    return availableWidth * ratio
  }
}

struct ThemeComponentStyles: Codable, Hashable {
  var layout: ThemeComponentLayout
  var homeHero: ThemeComponentStyle
  var suggestionCards: ThemeComponentStyle
  var composer: ThemeComponentStyle
  var sidebar: ThemeComponentStyle

  static let standard = ThemeComponentStyles(
    layout: .standard,
    homeHero: .standard,
    suggestionCards: .standard,
    composer: .standard,
    sidebar: .standard
  )

  var normalized: ThemeComponentStyles {
    ThemeComponentStyles(
      layout: layout.normalized,
      homeHero: homeHero.normalized,
      suggestionCards: suggestionCards.normalized,
      composer: composer.normalized,
      sidebar: sidebar.normalized
    )
  }
}

struct ThemeDecorationPresentation: Codable, Hashable {
  var opacity: Double
  var motion: ThemeDecorationMotion

  static let standard = ThemeDecorationPresentation(opacity: 1, motion: .off)

  var normalized: ThemeDecorationPresentation {
    ThemeDecorationPresentation(
      opacity: ThemeCompositionBounds.clamp(opacity, 0...1, fallback: 1),
      motion: motion
    )
  }
}

struct ThemeCompositionDecorationSettings: Codable, Hashable {
  var homeHeaderBadge: ThemeDecorationPresentation
  var composerCornerDecal: ThemeDecorationPresentation

  static let standard = ThemeCompositionDecorationSettings(
    homeHeaderBadge: .standard,
    composerCornerDecal: .standard
  )

  var normalized: ThemeCompositionDecorationSettings {
    ThemeCompositionDecorationSettings(
      homeHeaderBadge: homeHeaderBadge.normalized,
      composerCornerDecal: composerCornerDecal.normalized
    )
  }
}

struct ThemeCompositionVariantSettings: Codable, Hashable {
  var wide: ThemeCompositionDecorationSettings
  var compact: ThemeCompositionDecorationSettings

  static let standard = ThemeCompositionVariantSettings(wide: .standard, compact: .standard)

  var normalized: ThemeCompositionVariantSettings {
    ThemeCompositionVariantSettings(wide: wide.normalized, compact: compact.normalized)
  }
}

struct ThemeCompositionDecorationMetadata: Codable, Hashable {
  let image: String
  let opacity: Double?
  let motion: ThemeDecorationMotion?
}

struct ThemeCompositionVariantArtworks: Codable, Hashable {
  let homeHero: ThemeArtworkMetadata
  let homeBackground: ThemeArtworkMetadata
  let suggestionCards: ThemeArtworkMetadata?
  let composer: ThemeArtworkMetadata?
  let sidebar: ThemeArtworkMetadata?
}

struct ThemeCompositionVariantDecorations: Codable, Hashable {
  let homeHeaderBadge: ThemeCompositionDecorationMetadata?
  let composerCornerDecal: ThemeCompositionDecorationMetadata?
}

struct ThemeCompositionVariantMetadata: Codable, Hashable {
  let artworks: ThemeCompositionVariantArtworks
  let decorations: ThemeCompositionVariantDecorations?
}

struct ThemeCompositionVariantsMetadata: Codable, Hashable {
  let wide: ThemeCompositionVariantMetadata
  let compact: ThemeCompositionVariantMetadata

  func variant(_ variant: ThemeLayoutVariant) -> ThemeCompositionVariantMetadata {
    variant == .wide ? wide : compact
  }
}

private enum ThemeCompositionBounds {
  static func clamp(_ value: Double, _ range: ClosedRange<Double>, fallback: Double) -> Double {
    guard value.isFinite else { return fallback }
    return min(range.upperBound, max(range.lowerBound, value))
  }

  static func singleLine(_ value: String, maximum: Int) -> String {
    let cleaned = value.unicodeScalars.map { scalar -> Character in
      CharacterSet.controlCharacters.contains(scalar) || scalar == "\u{2028}" || scalar == "\u{2029}"
        ? " "
        : Character(String(scalar))
    }
    return String(String(cleaned).trimmingCharacters(in: .whitespacesAndNewlines).prefix(maximum))
  }

  static func normalizedID(_ value: String) -> String {
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
    let scalars = value.unicodeScalars.filter { allowed.contains($0) && $0.isASCII }
    let normalized = String(String.UnicodeScalarView(scalars)).prefix(80)
    return normalized.isEmpty ? ThemeLayer.makeID() : String(normalized)
  }

  static func normalizedAsset(_ value: String) -> String {
    singleLine(value, maximum: 4096)
  }
}

struct ThemeMetadata: Codable, Hashable {
  let schemaVersion: Int
  let kind: ThemeKind
  let id: String
  let name: String
  let brandSubtitle: String?
  let tagline: String?
  let projectPrefix: String?
  let projectLabel: String?
  let statusText: String?
  let quote: String?
  let image: String
  let appearance: String?
  let art: ThemeArtMetadata?
  let artworks: ThemeArtworksMetadata?
  let colors: ThemeColorsMetadata?
  let effects: ThemeEffects?
  let variants: ThemeCompositionVariantsMetadata?
  let components: ThemeComponentStyles?
  let composition: ThemeComposition?
  let taskBackground: ThemeCompositionSourceArtworkMetadata?

  func artwork(for role: ThemeArtworkRole) -> ThemeArtworkMetadata {
    if let artwork = artworks?.artwork(for: role) {
      return ThemeArtworkMetadata(
        image: artwork.image,
        focusX: artwork.focusX ?? art?.focusX,
        focusY: artwork.focusY ?? art?.focusY,
        zoom: ThemeArtworkZoom.clamp(
          artwork.zoom ?? art?.zoom ?? ThemeArtworkZoom.defaultValue
        ),
        effects: artwork.effects
      )
    }
    return ThemeArtworkMetadata(
      image: image,
      focusX: art?.focusX,
      focusY: art?.focusY,
      zoom: ThemeArtworkZoom.clamp(art?.zoom ?? ThemeArtworkZoom.defaultValue),
      effects: nil
    )
  }
}

extension ThemeMetadata {
  private enum CodingKeys: String, CodingKey {
    case schemaVersion, kind, id, name, brandSubtitle, tagline, projectPrefix, projectLabel
    case statusText, quote, image, appearance, art, artworks, colors, effects
    case variants, components, composition, taskBackground
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    let schemaVersion = try values.decode(Int.self, forKey: .schemaVersion)
    let kind = schemaVersion == 1
      ? try values.decodeIfPresent(ThemeKind.self, forKey: .kind) ?? .standard
      : try values.decode(ThemeKind.self, forKey: .kind)
    self.init(
      schemaVersion: schemaVersion,
      kind: kind,
      id: try values.decode(String.self, forKey: .id),
      name: try values.decode(String.self, forKey: .name),
      brandSubtitle: try values.decodeIfPresent(String.self, forKey: .brandSubtitle),
      tagline: try values.decodeIfPresent(String.self, forKey: .tagline),
      projectPrefix: try values.decodeIfPresent(String.self, forKey: .projectPrefix),
      projectLabel: try values.decodeIfPresent(String.self, forKey: .projectLabel),
      statusText: try values.decodeIfPresent(String.self, forKey: .statusText),
      quote: try values.decodeIfPresent(String.self, forKey: .quote),
      image: try values.decode(String.self, forKey: .image),
      appearance: try values.decodeIfPresent(String.self, forKey: .appearance),
      art: try values.decodeIfPresent(ThemeArtMetadata.self, forKey: .art),
      artworks: try values.decodeIfPresent(ThemeArtworksMetadata.self, forKey: .artworks),
      colors: try values.decodeIfPresent(ThemeColorsMetadata.self, forKey: .colors),
      effects: try values.decodeIfPresent(ThemeEffects.self, forKey: .effects),
      variants: try values.decodeIfPresent(ThemeCompositionVariantsMetadata.self, forKey: .variants),
      components: try values.decodeIfPresent(ThemeComponentStyles.self, forKey: .components),
      composition: try values.decodeIfPresent(ThemeComposition.self, forKey: .composition),
      taskBackground: try values.decodeIfPresent(
        ThemeCompositionSourceArtworkMetadata.self,
        forKey: .taskBackground
      )
    )
  }

  func encode(to encoder: Encoder) throws {
    var values = encoder.container(keyedBy: CodingKeys.self)
    try values.encode(schemaVersion, forKey: .schemaVersion)
    if kind == .composition { try values.encode(kind, forKey: .kind) }
    try values.encode(id, forKey: .id)
    try values.encode(name, forKey: .name)
    try values.encodeIfPresent(brandSubtitle, forKey: .brandSubtitle)
    try values.encodeIfPresent(tagline, forKey: .tagline)
    try values.encodeIfPresent(projectPrefix, forKey: .projectPrefix)
    try values.encodeIfPresent(projectLabel, forKey: .projectLabel)
    try values.encodeIfPresent(statusText, forKey: .statusText)
    try values.encodeIfPresent(quote, forKey: .quote)
    try values.encode(image, forKey: .image)
    try values.encodeIfPresent(appearance, forKey: .appearance)
    try values.encodeIfPresent(art, forKey: .art)
    try values.encodeIfPresent(artworks, forKey: .artworks)
    try values.encodeIfPresent(colors, forKey: .colors)
    try values.encodeIfPresent(effects, forKey: .effects)
    try values.encodeIfPresent(variants, forKey: .variants)
    try values.encodeIfPresent(components, forKey: .components)
    try values.encodeIfPresent(composition, forKey: .composition)
    try values.encodeIfPresent(taskBackground, forKey: .taskBackground)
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
  var kind: ThemeKind { metadata.kind }
  var isBuiltIn: Bool { libraryID.hasPrefix("preset-") }

  func artworkURL(for role: ThemeArtworkRole) -> URL {
    containedImageURL(named: metadata.artwork(for: role).image) ?? imageURL
  }

  func sourceArtworkURL(
    for source: ThemeCompositionSourceArtworkMetadata
  ) -> URL? {
    containedImageURL(named: source.image)
  }

  private func containedImageURL(named imageName: String) -> URL? {
    let candidate = directoryURL.appendingPathComponent(imageName).standardizedFileURL
    let root = directoryURL.resolvingSymlinksInPath().standardizedFileURL
    let values = try? candidate.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
    let resolved = candidate.resolvingSymlinksInPath().standardizedFileURL
    guard imageName == URL(fileURLWithPath: imageName).lastPathComponent,
      values?.isRegularFile == true,
      values?.isSymbolicLink != true,
      resolved.deletingLastPathComponent() == root
    else { return nil }
    return resolved
  }
}

struct ThemeArtworkDraft: Codable, Hashable {
  let role: ThemeArtworkRole
  var imageURL: URL
  var automaticFocus: Bool
  var focusX: Double
  var focusY: Double
  var zoom: Double
  var effects: ThemeArtworkEffects?

  init(
    role: ThemeArtworkRole,
    imageURL: URL,
    automaticFocus: Bool = true,
    focusX: Double = 0.5,
    focusY: Double = 0.5,
    zoom: Double = ThemeArtworkZoom.defaultValue,
    effects: ThemeArtworkEffects? = nil
  ) {
    self.role = role
    self.imageURL = imageURL
    self.automaticFocus = automaticFocus
    self.focusX = ThemeColorCodec.clampUnit(focusX)
    self.focusY = ThemeColorCodec.clampUnit(focusY)
    self.zoom = ThemeArtworkZoom.clamp(zoom)
    self.effects = effects?.normalized
  }

  func effectiveFocus(analyzedFocus: ThemePreviewFocus?) -> ThemePreviewFocus {
    ThemeArtworkFocus.resolve(
      automaticFocus: automaticFocus,
      manualFocus: ThemePreviewFocus(x: focusX, y: focusY),
      analyzedFocus: analyzedFocus
    )
  }

  var normalized: ThemeArtworkDraft {
    ThemeArtworkDraft(
      role: role,
      imageURL: imageURL.standardizedFileURL,
      automaticFocus: automaticFocus,
      focusX: focusX,
      focusY: focusY,
      zoom: zoom,
      effects: effects?.normalized
    )
  }
}

struct ThemeEditorArtworks: Codable, Hashable {
  var homeHero: ThemeArtworkDraft
  var homeBackground: ThemeArtworkDraft
  var taskBackground: ThemeArtworkDraft

  func artwork(for role: ThemeArtworkRole) -> ThemeArtworkDraft {
    switch role {
    case .homeHero: return homeHero
    case .homeBackground: return homeBackground
    case .taskBackground: return taskBackground
    }
  }

  mutating func set(_ artwork: ThemeArtworkDraft, for role: ThemeArtworkRole) {
    switch role {
    case .homeHero: homeHero = artwork
    case .homeBackground: homeBackground = artwork
    case .taskBackground: taskBackground = artwork
    }
  }

  var all: [ThemeArtworkDraft] { [homeHero, homeBackground, taskBackground] }
}

struct ThemeEditorDraft: Codable, Hashable {
  var name: String
  var appearance: ThemeAppearance
  var safeArea: ThemeSafeArea
  var taskMode: ThemeTaskMode
  var artworks: ThemeEditorArtworks
  var palette: ThemePalette
  var effects: ThemeEffects?
  var effectsMode: ThemeEffectsPersistenceMode

  static func newTheme(imageURL: URL, suggestedName: String) -> ThemeEditorDraft {
    let artwork = { (role: ThemeArtworkRole) in
      ThemeArtworkDraft(role: role, imageURL: imageURL)
    }
    return ThemeEditorDraft(
      name: suggestedName,
      appearance: .auto,
      safeArea: .auto,
      taskMode: .auto,
      artworks: ThemeEditorArtworks(
        homeHero: artwork(.homeHero),
        homeBackground: artwork(.homeBackground),
        taskBackground: artwork(.taskBackground)
      ),
      palette: .automatic(for: .auto),
      effects: .studioDefault,
      effectsMode: .custom
    )
  }

  static func from(theme: ThemeItem, duplicate: Bool) -> ThemeEditorDraft {
    let appearance = ThemeAppearance(rawValue: theme.metadata.appearance ?? "") ?? .auto
    let safeArea = ThemeSafeArea(rawValue: theme.metadata.art?.safeArea ?? "") ?? .auto
    let taskMode = ThemeTaskMode(rawValue: theme.metadata.art?.taskMode ?? "") ?? .auto
    func artwork(_ role: ThemeArtworkRole) -> ThemeArtworkDraft {
      let metadata = theme.metadata.artwork(for: role)
      return ThemeArtworkDraft(
        role: role,
        imageURL: theme.artworkURL(for: role),
        automaticFocus: false,
        focusX: metadata.focusX ?? 0.5,
        focusY: metadata.focusY ?? 0.5,
        zoom: metadata.zoom ?? ThemeArtworkZoom.defaultValue,
        effects: metadata.effects?.resolved(
          fallback: theme.metadata.effects?.artwork ?? .legacy
        )
      )
    }
    let colors = theme.metadata.colors?.resolved(for: appearance) ?? .defaults(for: appearance)
    let hasExplicitColors = theme.metadata.colors.map { !$0.isEmpty } ?? false
    return ThemeEditorDraft(
      name: duplicate ? "\(theme.name) 副本" : theme.name,
      appearance: appearance,
      safeArea: safeArea,
      taskMode: taskMode,
      artworks: ThemeEditorArtworks(
        homeHero: artwork(.homeHero),
        homeBackground: artwork(.homeBackground),
        taskBackground: artwork(.taskBackground)
      ),
      palette: ThemePalette(
        mode: hasExplicitColors ? .custom : .automatic,
        colors: colors,
        persistenceMode: .inherit,
        sourceColors: theme.metadata.colors
      ),
      effects: theme.metadata.effects?.normalized,
      effectsMode: .inherit
    )
  }

  var normalized: ThemeEditorDraft {
    var artworks = artworks
    for role in ThemeArtworkRole.allCases {
      artworks.set(artworks.artwork(for: role).normalized, for: role)
    }
    return ThemeEditorDraft(
      name: String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80)),
      appearance: appearance,
      safeArea: safeArea,
      taskMode: taskMode,
      artworks: artworks,
      palette: ThemePalette(
        mode: palette.mode,
        colors: palette.colors.normalized,
        persistenceMode: palette.persistenceMode,
        sourceColors: palette.sourceColors
      ),
      effects: effects?.normalized,
      effectsMode: effectsMode
    )
  }

  func resolvingAutomaticFocus(
    _ analyzedFocus: [ThemeArtworkRole: ThemePreviewFocus]
  ) -> ThemeEditorDraft {
    var resolved = self
    for role in ThemeArtworkRole.allCases {
      var artwork = resolved.artworks.artwork(for: role)
      let focus = artwork.effectiveFocus(analyzedFocus: analyzedFocus[role])
      artwork.focusX = focus.x
      artwork.focusY = focus.y
      resolved.artworks.set(artwork, for: role)
    }
    return resolved
  }
}

struct ThemeCompositionDraft: Codable, Hashable {
  var name: String
  var brandSubtitle: String
  var tagline: String
  var projectPrefix: String
  var projectLabel: String
  var statusText: String
  var quote: String
  var appearance: ThemeAppearance
  var safeArea: ThemeSafeArea
  var taskMode: ThemeTaskMode
  var taskBackground: ThemeArtworkDraft
  var palette: ThemePalette
  var effects: ThemeEffects?
  var composition: ThemeComposition
  var components: ThemeComponentStyles
  var variantSettings: ThemeCompositionVariantSettings

  init(
    name: String,
    brandSubtitle: String = "PALETIDE",
    tagline: String = "",
    projectPrefix: String = "选择项目 · ",
    projectLabel: String = "◉  选择项目",
    statusText: String = "PALETIDE ACTIVE",
    quote: String = "MAKE SOMETHING WONDERFUL",
    appearance: ThemeAppearance = .auto,
    safeArea: ThemeSafeArea = .none,
    taskMode: ThemeTaskMode = .ambient,
    taskBackground: ThemeArtworkDraft,
    palette: ThemePalette = .automatic(for: .auto),
    effects: ThemeEffects? = .studioDefault,
    composition: ThemeComposition,
    components: ThemeComponentStyles = .standard,
    variantSettings: ThemeCompositionVariantSettings = .standard
  ) {
    self.name = name
    self.brandSubtitle = brandSubtitle
    self.tagline = tagline
    self.projectPrefix = projectPrefix
    self.projectLabel = projectLabel
    self.statusText = statusText
    self.quote = quote
    self.appearance = appearance
    self.safeArea = safeArea
    self.taskMode = taskMode
    self.taskBackground = taskBackground
    self.palette = palette
    self.effects = effects
    self.composition = composition
    self.components = components
    self.variantSettings = variantSettings
  }

  static func newTheme(
    template: ThemeCompositionTemplate,
    taskBackgroundURL: URL,
    suggestedName: String? = nil
  ) -> ThemeCompositionDraft {
    ThemeCompositionDraft(
      name: suggestedName ?? template.defaultThemeName,
      taskBackground: ThemeArtworkDraft(
        role: .taskBackground,
        imageURL: taskBackgroundURL,
        automaticFocus: false
      ),
      composition: .skeleton(template)
    )
  }

  static func from(theme: ThemeItem, duplicate: Bool) -> ThemeCompositionDraft {
    let appearance = ThemeAppearance(rawValue: theme.metadata.appearance ?? "") ?? .auto
    let safeArea = ThemeSafeArea(rawValue: theme.metadata.art?.safeArea ?? "") ?? .none
    let taskMode = ThemeTaskMode(rawValue: theme.metadata.art?.taskMode ?? "") ?? .ambient
    let colors = theme.metadata.colors?.resolved(for: appearance) ?? .defaults(for: appearance)
    let hasExplicitColors = theme.metadata.colors.map { !$0.isEmpty } ?? false
    var composition: ThemeComposition
    if theme.kind == .composition, var source = theme.metadata.composition {
      source.resolveAssets(relativeTo: theme.directoryURL)
      composition = source
    } else {
      composition = ThemeComposition(template: .blank, layers: [
        .image(
          assetURL: theme.artworkURL(for: .homeBackground),
          region: .homeBackground,
          isBackground: true
        ),
        .image(
          assetURL: theme.artworkURL(for: .homeHero),
          region: .homeHero,
          isBackground: true
        ),
      ], taskBackgroundHidden: taskMode == .off)
    }
    composition.promoteLegacyBackgrounds()
    let runtimeTask = theme.metadata.artwork(for: .taskBackground)
    let sourceTask = theme.kind == .composition ? theme.metadata.taskBackground : nil
    let sourceTaskURL = sourceTask.flatMap { theme.sourceArtworkURL(for: $0) }
    let taskBackground: ThemeArtworkDraft
    if let sourceTask, let sourceTaskURL {
      taskBackground = ThemeArtworkDraft(
        role: .taskBackground,
        imageURL: sourceTaskURL,
        automaticFocus: false,
        focusX: sourceTask.focusX ?? 0.5,
        focusY: sourceTask.focusY ?? 0.5,
        zoom: sourceTask.zoom ?? 1,
        effects: sourceTask.effects?.resolved(
          fallback: theme.metadata.effects?.artwork ?? .legacy
        )
      )
    } else {
      let fallbackIsRenderedOutput = theme.kind == .composition
      taskBackground = ThemeArtworkDraft(
        role: .taskBackground,
        imageURL: theme.artworkURL(for: .taskBackground),
        automaticFocus: false,
        focusX: fallbackIsRenderedOutput ? 0.5 : runtimeTask.focusX ?? 0.5,
        focusY: fallbackIsRenderedOutput ? 0.5 : runtimeTask.focusY ?? 0.5,
        zoom: fallbackIsRenderedOutput ? 1 : runtimeTask.zoom ?? 1,
        effects: fallbackIsRenderedOutput
          ? .legacy
          : runtimeTask.effects?.resolved(fallback: theme.metadata.effects?.artwork ?? .legacy)
      )
    }
    return ThemeCompositionDraft(
      name: duplicate ? "\(theme.name) 副本" : theme.name,
      brandSubtitle: theme.metadata.brandSubtitle ?? "PALETIDE",
      tagline: theme.metadata.tagline ?? "",
      projectPrefix: theme.metadata.projectPrefix ?? "选择项目 · ",
      projectLabel: theme.metadata.projectLabel ?? "◉  选择项目",
      statusText: theme.metadata.statusText ?? "PALETIDE ACTIVE",
      quote: theme.metadata.quote ?? "MAKE SOMETHING WONDERFUL",
      appearance: appearance,
      safeArea: safeArea,
      taskMode: taskMode,
      taskBackground: taskBackground,
      palette: ThemePalette(
        mode: hasExplicitColors ? .custom : .automatic,
        colors: colors,
        persistenceMode: hasExplicitColors ? .custom : .auto,
        sourceColors: theme.metadata.colors
      ),
      effects: theme.metadata.effects?.normalized ?? .studioDefault,
      composition: composition,
      components: theme.metadata.components?.normalized ?? .standard,
      variantSettings: settings(from: theme.metadata.variants)
    )
  }

  var normalized: ThemeCompositionDraft {
    ThemeCompositionDraft(
      name: ThemeCompositionBounds.singleLine(name, maximum: 80),
      brandSubtitle: ThemeCompositionBounds.singleLine(brandSubtitle, maximum: 80),
      tagline: ThemeCompositionBounds.singleLine(tagline, maximum: 160),
      projectPrefix: ThemeCompositionBounds.singleLine(projectPrefix, maximum: 80),
      projectLabel: ThemeCompositionBounds.singleLine(projectLabel, maximum: 80),
      statusText: ThemeCompositionBounds.singleLine(statusText, maximum: 80),
      quote: ThemeCompositionBounds.singleLine(quote, maximum: 80),
      appearance: appearance,
      safeArea: safeArea,
      taskMode: taskMode,
      taskBackground: taskBackground.normalized,
      palette: ThemePalette(
        mode: palette.mode,
        colors: palette.colors.normalized,
        persistenceMode: palette.persistenceMode,
        sourceColors: palette.sourceColors
      ),
      effects: effects?.normalized,
      composition: composition.normalized,
      components: components.normalized,
      variantSettings: variantSettings.normalized
    )
  }

  mutating func resolveAssets(relativeTo rootURL: URL) {
    composition.resolveAssets(relativeTo: rootURL)
  }

  private static func settings(
    from variants: ThemeCompositionVariantsMetadata?
  ) -> ThemeCompositionVariantSettings {
    func settings(
      _ metadata: ThemeCompositionVariantDecorations?
    ) -> ThemeCompositionDecorationSettings {
      ThemeCompositionDecorationSettings(
        homeHeaderBadge: ThemeDecorationPresentation(
          opacity: metadata?.homeHeaderBadge?.opacity ?? 1,
          motion: metadata?.homeHeaderBadge?.motion ?? .off
        ),
        composerCornerDecal: ThemeDecorationPresentation(
          opacity: metadata?.composerCornerDecal?.opacity ?? 1,
          motion: metadata?.composerCornerDecal?.motion ?? .off
        )
      )
    }
    return ThemeCompositionVariantSettings(
      wide: settings(variants?.wide.decorations),
      compact: settings(variants?.compact.decorations)
    )
  }
}

struct ThemeCompositionEditorSession: Identifiable, Hashable {
  let id: UUID
  let origin: ThemeEditorOrigin
  let draft: ThemeCompositionDraft

  init(origin: ThemeEditorOrigin, draft: ThemeCompositionDraft, id: UUID = UUID()) {
    self.id = id
    self.origin = origin
    self.draft = draft
  }
}

struct ThemeCompositionRenderedVariant: Hashable {
  let homeBackgroundURL: URL
  let homeHeroURL: URL
  let suggestionCardsURL: URL?
  let composerURL: URL?
  let sidebarURL: URL?
  let homeHeaderBadgeURL: URL?
  let composerCornerDecalURL: URL?

  init(
    homeBackgroundURL: URL,
    homeHeroURL: URL,
    suggestionCardsURL: URL? = nil,
    composerURL: URL? = nil,
    sidebarURL: URL? = nil,
    homeHeaderBadgeURL: URL? = nil,
    composerCornerDecalURL: URL? = nil
  ) {
    self.homeBackgroundURL = homeBackgroundURL
    self.homeHeroURL = homeHeroURL
    self.suggestionCardsURL = suggestionCardsURL
    self.composerURL = composerURL
    self.sidebarURL = sidebarURL
    self.homeHeaderBadgeURL = homeHeaderBadgeURL
    self.composerCornerDecalURL = composerCornerDecalURL
  }

  func url(for region: ThemeLayerRegion) -> URL? {
    switch region {
    case .homeBackground: return homeBackgroundURL
    case .homeHero: return homeHeroURL
    case .suggestionCards: return suggestionCardsURL
    case .composer: return composerURL
    case .sidebar: return sidebarURL
    case .homeHeaderBadge: return homeHeaderBadgeURL
    case .composerCornerDecal: return composerCornerDecalURL
    case .taskBackground: return nil
    }
  }
}

struct ThemeCompositionRenderResult: Hashable {
  let outputDirectoryURL: URL
  let wide: ThemeCompositionRenderedVariant
  let compact: ThemeCompositionRenderedVariant
  let taskBackgroundURL: URL

  func variant(_ variant: ThemeLayoutVariant) -> ThemeCompositionRenderedVariant {
    variant == .wide ? wide : compact
  }
}

struct ThemeCompositionOptionsRequest: Encodable {
  let schemaVersion = 2
  let kind = ThemeKind.composition
  let operation: String
  let libraryID: String?
  let apply: Bool
  let name: String
  let brandSubtitle: String?
  let tagline: String?
  let projectPrefix: String?
  let projectLabel: String?
  let statusText: String?
  let quote: String?
  let appearance: String
  let art: ThemeArtMetadata
  let artworks: ThemeCompositionRequestArtworks
  let colors: ThemeRequestColors?
  let effects: ThemeEffects?
  let variants: ThemeCompositionRequestVariants
  let components: ThemeComponentStyles
  let composition: ThemeComposition
  let taskBackground: ThemeCompositionSourceArtworkMetadata

  init(
    origin: ThemeEditorOrigin,
    draft source: ThemeCompositionDraft,
    rendered: ThemeCompositionRenderResult,
    apply: Bool,
    assetRootURL: URL? = nil
  ) {
    var draft = source.normalized
    if let assetRootURL { draft.resolveAssets(relativeTo: assetRootURL) }
    let requestOrigin: ThemeEditorOrigin
    if case .duplicate(let sourceLibraryID) = origin, sourceLibraryID.hasPrefix("preset-") {
      requestOrigin = .create
    } else {
      requestOrigin = origin
    }
    operation = requestOrigin.operation
    libraryID = requestOrigin.libraryID
    self.apply = apply
    name = draft.name
    brandSubtitle = draft.brandSubtitle.isEmpty ? nil : draft.brandSubtitle
    tagline = draft.tagline.isEmpty ? nil : draft.tagline
    projectPrefix = draft.projectPrefix.isEmpty ? nil : draft.projectPrefix
    projectLabel = draft.projectLabel.isEmpty ? nil : draft.projectLabel
    statusText = draft.statusText.isEmpty ? nil : draft.statusText
    quote = draft.quote.isEmpty ? nil : draft.quote
    appearance = draft.appearance.rawValue
    art = ThemeArtMetadata(
      focusX: nil,
      focusY: nil,
      zoom: nil,
      safeArea: draft.safeArea.rawValue,
      taskMode: draft.taskMode.rawValue
    )
    artworks = ThemeCompositionRequestArtworks(rendered: rendered)
    colors = draft.palette.persistenceMode == .auto
      ? nil
      : ThemeRequestColors(draft.palette.colors.normalized)
    effects = draft.effects?.normalized
    variants = ThemeCompositionRequestVariants(
      rendered: rendered,
      settings: draft.variantSettings
    )
    components = draft.components.normalized
    let taskBackground = draft.taskBackground.normalized
    let effects = taskBackground.effects ?? draft.effects?.artwork ?? .legacy
    self.taskBackground = ThemeCompositionSourceArtworkMetadata(
      image: taskBackground.imageURL.path,
      focusX: taskBackground.focusX,
      focusY: taskBackground.focusY,
      zoom: taskBackground.zoom,
      effects: ThemeArtworkEffectsMetadata(
        opacity: effects.opacity,
        brightness: effects.brightness,
        saturation: effects.saturation,
        blur: effects.blur,
        scrim: effects.scrim
      )
    )
    composition = draft.composition.normalized
  }
}

struct ThemeCompositionRequestArtwork: Encodable {
  let image: String
  let focusX: Double?
  let focusY: Double?
  let zoom: Double?
  let effects: ThemeArtworkEffects?

  init(
    imageURL: URL,
    focusX: Double? = 0.5,
    focusY: Double? = 0.5,
    zoom: Double? = 1,
    effects: ThemeArtworkEffects? = nil
  ) {
    image = imageURL.standardizedFileURL.path
    self.focusX = focusX.map(ThemeColorCodec.clampUnit)
    self.focusY = focusY.map(ThemeColorCodec.clampUnit)
    self.zoom = zoom.map(ThemeArtworkZoom.clamp)
    self.effects = effects?.normalized
  }
}

struct ThemeCompositionRequestArtworks: Encodable {
  let homeHero: ThemeCompositionRequestArtwork
  let homeBackground: ThemeCompositionRequestArtwork
  let taskBackground: ThemeCompositionRequestArtwork

  init(rendered: ThemeCompositionRenderResult) {
    homeHero = ThemeCompositionRequestArtwork(imageURL: rendered.wide.homeHeroURL)
    homeBackground = ThemeCompositionRequestArtwork(imageURL: rendered.wide.homeBackgroundURL)
    taskBackground = ThemeCompositionRequestArtwork(
      imageURL: rendered.taskBackgroundURL,
      focusX: 0.5,
      focusY: 0.5,
      zoom: 1,
      effects: .legacy
    )
  }
}

struct ThemeCompositionRequestDecoration: Encodable {
  let image: String
  let opacity: Double
  let motion: ThemeDecorationMotion

  init(imageURL: URL, presentation: ThemeDecorationPresentation) {
    let presentation = presentation.normalized
    image = imageURL.standardizedFileURL.path
    opacity = presentation.opacity
    motion = presentation.motion
  }
}

struct ThemeCompositionRequestVariantArtworks: Encodable {
  let homeHero: ThemeCompositionRequestArtwork
  let homeBackground: ThemeCompositionRequestArtwork
  let suggestionCards: ThemeCompositionRequestArtwork?
  let composer: ThemeCompositionRequestArtwork?
  let sidebar: ThemeCompositionRequestArtwork?
}

struct ThemeCompositionRequestVariantDecorations: Encodable {
  let homeHeaderBadge: ThemeCompositionRequestDecoration?
  let composerCornerDecal: ThemeCompositionRequestDecoration?
}

struct ThemeCompositionRequestVariant: Encodable {
  let artworks: ThemeCompositionRequestVariantArtworks
  let decorations: ThemeCompositionRequestVariantDecorations

  init(
    rendered: ThemeCompositionRenderedVariant,
    settings: ThemeCompositionDecorationSettings
  ) {
    artworks = ThemeCompositionRequestVariantArtworks(
      homeHero: ThemeCompositionRequestArtwork(imageURL: rendered.homeHeroURL),
      homeBackground: ThemeCompositionRequestArtwork(imageURL: rendered.homeBackgroundURL),
      suggestionCards: rendered.suggestionCardsURL.map { ThemeCompositionRequestArtwork(imageURL: $0) },
      composer: rendered.composerURL.map { ThemeCompositionRequestArtwork(imageURL: $0) },
      sidebar: rendered.sidebarURL.map { ThemeCompositionRequestArtwork(imageURL: $0) }
    )
    decorations = ThemeCompositionRequestVariantDecorations(
      homeHeaderBadge: rendered.homeHeaderBadgeURL.map {
        ThemeCompositionRequestDecoration(imageURL: $0, presentation: settings.homeHeaderBadge)
      },
      composerCornerDecal: rendered.composerCornerDecalURL.map {
        ThemeCompositionRequestDecoration(imageURL: $0, presentation: settings.composerCornerDecal)
      }
    )
  }
}

struct ThemeCompositionRequestVariants: Encodable {
  let wide: ThemeCompositionRequestVariant
  let compact: ThemeCompositionRequestVariant

  init(rendered: ThemeCompositionRenderResult, settings: ThemeCompositionVariantSettings) {
    wide = ThemeCompositionRequestVariant(rendered: rendered.wide, settings: settings.wide)
    compact = ThemeCompositionRequestVariant(rendered: rendered.compact, settings: settings.compact)
  }
}

struct ThemeEditorSession: Identifiable, Hashable {
  let id: UUID
  let origin: ThemeEditorOrigin
  let draft: ThemeEditorDraft

  init(origin: ThemeEditorOrigin, draft: ThemeEditorDraft, id: UUID = UUID()) {
    self.id = id
    self.origin = origin
    self.draft = draft
  }
}

struct ThemeOptionsRequest: Encodable {
  let schemaVersion = 1
  let operation: String
  let libraryID: String?
  let apply: Bool
  let name: String
  let appearance: String
  let safeArea: String
  let taskMode: String
  let artworks: ThemeOptionsArtworks
  let colorsMode: String
  let colors: ThemeRequestColors?
  let effectsMode: String
  let effects: ThemeEffects?

  init(origin: ThemeEditorOrigin, draft source: ThemeEditorDraft, apply: Bool) {
    let draft = source.normalized
    let requestOrigin: ThemeEditorOrigin
    if case .duplicate(let sourceLibraryID) = origin, sourceLibraryID.hasPrefix("preset-") {
      // Bundled presets may not exist in the installed state library yet. The
      // editor already supplies their validated image paths and settings.
      requestOrigin = .create
    } else {
      requestOrigin = origin
    }
    operation = requestOrigin.operation
    libraryID = requestOrigin.libraryID
    self.apply = apply
    name = draft.name
    appearance = draft.appearance.rawValue
    safeArea = draft.safeArea.rawValue
    taskMode = draft.taskMode.rawValue
    let isBundledCreate = requestOrigin.operation == "create" && origin.operation == "duplicate"
    let resolvedColorsMode: ThemeColorsPersistenceMode
    if isBundledCreate, draft.palette.persistenceMode == .inherit,
      draft.palette.sourceColors == nil
    {
      resolvedColorsMode = .auto
    } else {
      resolvedColorsMode = draft.palette.persistenceMode
    }
    let resolvedEffectsMode: ThemeEffectsPersistenceMode
    if isBundledCreate, draft.effectsMode == .inherit {
      let hasAnyEffects = draft.effects != nil || draft.artworks.all.contains { $0.effects != nil }
      resolvedEffectsMode = hasAnyEffects ? .custom : .classic
    } else {
      resolvedEffectsMode = draft.effectsMode
    }
    artworks = ThemeOptionsArtworks(
      draft.artworks,
      includeEffects: resolvedEffectsMode == .custom
    )
    colorsMode = resolvedColorsMode.rawValue
    if resolvedColorsMode == .custom {
      colors = ThemeRequestColors(draft.palette.colors.normalized)
    } else if isBundledCreate, resolvedColorsMode == .inherit, let source = draft.palette.sourceColors {
      colors = ThemeRequestColors(source)
    } else {
      colors = nil
    }
    effectsMode = resolvedEffectsMode.rawValue
    effects = resolvedEffectsMode == .custom ? (draft.effects ?? .legacy).normalized : nil
  }
}

struct ThemeRequestColors: Encodable {
  let background: String?
  let panel: String?
  let panelAlt: String?
  let accent: String?
  let accentAlt: String?
  let secondary: String?
  let highlight: String?
  let text: String?
  let muted: String?
  let line: String?

  init(_ colors: ThemeColors) {
    background = colors.background
    panel = colors.panel
    panelAlt = colors.panelAlt
    accent = colors.accent
    accentAlt = colors.accentAlt
    secondary = colors.secondary
    highlight = colors.highlight
    text = colors.text
    muted = colors.muted
    line = colors.line
  }

  init(_ colors: ThemeColorsMetadata) {
    background = colors.background
    panel = colors.panel
    panelAlt = colors.panelAlt
    accent = colors.accent
    accentAlt = colors.accentAlt
    secondary = colors.secondary
    highlight = colors.highlight
    text = colors.text
    muted = colors.muted
    line = colors.line
  }
}

struct ThemeOptionsArtworks: Encodable {
  let homeHero: ThemeOptionsArtwork
  let homeBackground: ThemeOptionsArtwork
  let taskBackground: ThemeOptionsArtwork

  init(_ artworks: ThemeEditorArtworks, includeEffects: Bool) {
    homeHero = ThemeOptionsArtwork(artworks.homeHero, includeEffects: includeEffects)
    homeBackground = ThemeOptionsArtwork(artworks.homeBackground, includeEffects: includeEffects)
    taskBackground = ThemeOptionsArtwork(artworks.taskBackground, includeEffects: includeEffects)
  }
}

struct ThemeOptionsArtwork: Encodable {
  let image: String
  let focusX: Double
  let focusY: Double
  let zoom: Double
  let effects: ThemeArtworkEffects?

  init(_ artwork: ThemeArtworkDraft, includeEffects: Bool) {
    let normalized = artwork.normalized
    image = normalized.imageURL.path
    focusX = normalized.focusX
    focusY = normalized.focusY
    zoom = normalized.zoom
    effects = includeEffects ? normalized.effects : nil
  }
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
