import AppKit
import ImageIO
import SwiftUI

private let brandColor = Color(red: 0.84, green: 0.24, blue: 0.31)

struct RootView: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    NavigationSplitView {
      SidebarView()
        .environmentObject(model)
        .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 230)
    } detail: {
      Group {
        switch model.selectedSection {
        case .themes:
          ThemeLibraryView()
        case .system:
          SystemStatusView()
        case .about:
          AboutPrivacyView()
        }
      }
      .environmentObject(model)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .tint(brandColor)
    .toolbar {
      ToolbarItemGroup(placement: .primaryAction) {
        if model.selectedSection == .themes {
          Button {
            model.chooseImage()
          } label: {
            Label("导入图片", systemImage: "photo.on.rectangle")
          }
          .disabled(model.isBusy)
          .help("导入本地图片")
        }

        Button {
          Task { await model.refresh() }
        } label: {
          Image(systemName: "arrow.clockwise")
        }
        .disabled(model.isBusy)
        .help("刷新")
      }
    }
    .alert(item: $model.notice) { notice in
      alert(for: notice)
    }
    .sheet(item: $model.pendingImport) { selection in
      ImportThemeSheet(selection: selection)
        .environmentObject(model)
    }
    .sheet(isPresented: $model.showsDiagnostics) {
      DiagnosticsSheet(text: model.diagnosticsText, onExport: model.exportDiagnostics)
    }
    .overlay {
      if model.isBusy {
        BusyOverlay(title: model.operationTitle) { model.cancelCurrentOperation() }
      }
    }
    .overlay(alignment: .bottom) {
      if let toast = model.toast {
        ToastView(message: toast)
          .padding(.bottom, 22)
          .transition(.move(edge: .bottom).combined(with: .opacity))
      }
    }
    .animation(.easeOut(duration: 0.18), value: model.toast)
  }

  private func alert(for notice: UserNotice) -> Alert {
    if notice.action == .installComponents {
      return Alert(
        title: Text(notice.title),
        message: Text(notice.message),
        primaryButton: .default(Text(model.setupButtonTitle)) {
          Task { await model.installComponents() }
        },
        secondaryButton: .cancel(Text("稍后"))
      )
    }
    return Alert(
      title: Text(notice.title),
      message: Text(notice.message),
      dismissButton: .default(Text("好"))
    )
  }
}

private struct SidebarView: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 11) {
        Image(nsImage: NSApplication.shared.applicationIconImage)
          .resizable()
          .interpolation(.high)
        .frame(width: 34, height: 34)

        VStack(alignment: .leading, spacing: 2) {
          Text("Paletide")
            .font(.system(size: 15, weight: .semibold))
          Text(model.engine.bundledVersion.isEmpty ? "macOS" : "v\(model.engine.bundledVersion)")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        Spacer(minLength: 0)
      }
      .padding(.horizontal, 14)
      .padding(.top, 15)
      .padding(.bottom, 12)

      List(AppSection.allCases, selection: $model.selectedSection) { section in
        Label(section.title, systemImage: section.symbol)
          .tag(section)
      }
      .listStyle(.sidebar)

      Divider()
      HStack(spacing: 8) {
        Circle()
          .fill(statusColor)
          .frame(width: 8, height: 8)
        VStack(alignment: .leading, spacing: 1) {
          Text(model.status.sessionTitle)
            .font(.system(size: 12, weight: .medium))
          Text(model.status.themeName.isEmpty ? "未选择主题" : model.status.themeName)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        Spacer(minLength: 0)
      }
      .padding(14)
    }
  }

  private var statusColor: Color {
    switch model.status.session {
    case "active": return .green
    case "paused": return .orange
    case "stale", "unknown": return .red
    default: return .secondary
    }
  }
}

private struct ThemeLibraryView: View {
  @EnvironmentObject private var model: AppModel
  private let columns = [GridItem(.adaptive(minimum: 230, maximum: 310), spacing: 16)]

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        HStack(alignment: .firstTextBaseline) {
          VStack(alignment: .leading, spacing: 4) {
            Text("主题库")
              .font(.system(size: 24, weight: .semibold))
            Text(model.activeThemeID == nil ? "选择一套主题" : "当前：\(model.status.themeName)")
              .font(.subheadline)
              .foregroundStyle(.secondary)
          }
          Spacer()
          if !model.themes.isEmpty {
            Text("\(model.themes.count) 套")
              .font(.subheadline.monospacedDigit())
              .foregroundStyle(.secondary)
          }
        }

        if model.needsSetup {
          SetupBanner()
            .environmentObject(model)
        }

        if model.themes.isEmpty {
          EmptyThemesView()
            .environmentObject(model)
        } else {
          LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
            ForEach(model.themes) { theme in
              ThemeCard(
                theme: theme,
                isActive: model.activeThemeID == theme.metadataID,
                isSelected: model.selectedThemeID == theme.libraryID
              )
              .environmentObject(model)
            }
          }
        }
      }
      .padding(24)
    }
    .background(Color(nsColor: .windowBackgroundColor))
  }
}

private struct SetupBanner: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: model.isCodexReady ? "shippingbox.fill" : "exclamationmark.triangle.fill")
        .font(.system(size: 20))
        .foregroundStyle(model.isCodexReady ? brandColor : .orange)
        .frame(width: 28)

      VStack(alignment: .leading, spacing: 3) {
        Text(model.isCodexReady ? "主题组件尚未就绪" : setupTitle)
          .font(.system(size: 14, weight: .semibold))
        Text(setupDetail)
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      Spacer()
      if model.isCodexReady {
        Button(model.setupButtonTitle) {
          Task { await model.installComponents() }
        }
        .buttonStyle(.borderedProminent)
      } else {
        Button(model.openCodexButtonTitle) { model.openCodex() }
          .buttonStyle(.bordered)
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 13)
    .background(Color(nsColor: .controlBackgroundColor))
    .overlay {
      RoundedRectangle(cornerRadius: 6)
        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
    }
    .clipShape(RoundedRectangle(cornerRadius: 6))
  }

  private var setupTitle: String {
    model.isCodexInstalled ? "请先完成 Codex 初始设置" : "未找到官方 Codex"
  }

  private var setupDetail: String {
    if model.isCodexReady { return "安装后即可一键切换主题" }
    if model.isCodexInstalled { return "打开 Codex 一次，完成设置后退出" }
    return "请先安装官方 macOS 桌面端"
  }
}

private struct ThemeCard: View {
  @EnvironmentObject private var model: AppModel
  let theme: ThemeItem
  let isActive: Bool
  let isSelected: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ZStack(alignment: .topTrailing) {
        ThemeImage(url: theme.imageURL, revision: theme.modifiedAt.timeIntervalSinceReferenceDate)
          .frame(maxWidth: .infinity)
          .aspectRatio(16 / 9, contentMode: .fit)
          .clipped()

        if isActive {
          Label("当前", systemImage: "checkmark.circle.fill")
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.regularMaterial)
            .clipShape(Capsule())
            .padding(8)
        }
      }

      VStack(alignment: .leading, spacing: 10) {
        HStack(alignment: .firstTextBaseline) {
          VStack(alignment: .leading, spacing: 3) {
            Text(theme.name)
              .font(.system(size: 15, weight: .semibold))
              .lineLimit(1)
            Text(theme.isBuiltIn ? "内置主题" : "我的主题")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
          Spacer(minLength: 8)
          if !theme.isBuiltIn {
            Button(role: .destructive) {
              model.deleteTheme(theme)
            } label: {
              Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("删除主题")
          }
        }

        HStack {
          Text(theme.tagline.isEmpty ? " " : theme.tagline)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
          Spacer(minLength: 8)
          Button(isActive ? "重新应用" : "应用") {
            Task { await model.applyTheme(theme) }
          }
          .buttonStyle(.borderedProminent)
          .controlSize(.small)
          .disabled(model.isBusy)
        }
      }
      .padding(12)
    }
    .background(Color(nsColor: .controlBackgroundColor))
    .overlay {
      RoundedRectangle(cornerRadius: 6)
        .stroke(isSelected ? brandColor : Color(nsColor: .separatorColor), lineWidth: isSelected ? 2 : 1)
    }
    .clipShape(RoundedRectangle(cornerRadius: 6))
    .contentShape(Rectangle())
    .onTapGesture { model.selectedThemeID = theme.libraryID }
  }
}

private struct ThemeImage: View {
  @State private var image: NSImage?
  let url: URL
  var revision: TimeInterval = 0

  var body: some View {
    Group {
      if let image {
        Image(nsImage: image)
          .resizable()
          .interpolation(.high)
          .scaledToFill()
      } else {
        ZStack {
          Color(nsColor: .underPageBackgroundColor)
          Image(systemName: "photo")
            .font(.system(size: 26))
            .foregroundStyle(.secondary)
        }
      }
    }
    .task(id: "\(url.path)|\(revision)") {
      image = await downsampledThemeImage(at: url)
    }
  }
}

private func downsampledThemeImage(at url: URL) async -> NSImage? {
  await withCheckedContinuation { continuation in
    DispatchQueue.global(qos: .userInitiated).async {
      guard let source = CGImageSourceCreateWithURL(url as CFURL, [
        kCGImageSourceShouldCache: false,
      ] as CFDictionary),
        let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: 1200,
          kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary)
      else {
        continuation.resume(returning: nil)
        return
      }
      continuation.resume(returning: NSImage(cgImage: cgImage, size: .zero))
    }
  }
}

private struct EmptyThemesView: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    VStack(spacing: 12) {
      Image(systemName: "paintpalette")
        .font(.system(size: 34))
        .foregroundStyle(.secondary)
      Text("还没有主题")
        .font(.headline)
      Button {
        model.chooseImage()
      } label: {
        Label("导入图片", systemImage: "photo.on.rectangle")
      }
      .buttonStyle(.borderedProminent)
    }
    .frame(maxWidth: .infinity, minHeight: 280)
  }
}

private struct SystemStatusView: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        VStack(alignment: .leading, spacing: 4) {
          Text("运行状态")
            .font(.system(size: 24, weight: .semibold))
          Text(model.status.themeName.isEmpty ? "Paletide" : model.status.themeName)
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }

        if model.status.session == "stale" || model.status.session == "unknown" {
          HStack(spacing: 12) {
            Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
              .font(.system(size: 18))
              .foregroundStyle(.orange)
              .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
              Text("主题连接需要修复")
                .font(.system(size: 14, weight: .semibold))
              Text("可能是 Codex 重开或组件更新后连接已失效。")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Button("修复连接") { Task { await model.startSkin() } }
              .buttonStyle(.borderedProminent)
              .disabled(model.isBusy)
          }
          .padding(.horizontal, 16)
          .frame(minHeight: 58)
          .background(Color(nsColor: .controlBackgroundColor))
          .clipShape(RoundedRectangle(cornerRadius: 6))
          .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)) }
        }

        VStack(spacing: 0) {
          StatusRow(title: "主题会话", value: model.status.sessionTitle, symbol: "paintbrush.pointed.fill", color: sessionColor)
          Divider().padding(.leading, 44)
          StatusRow(title: "Codex", value: model.status.codexRunning ? "已打开" : "未打开", symbol: "app.fill", color: model.status.codexRunning ? .green : .secondary)
          Divider().padding(.leading, 44)
          StatusRow(title: "本地连接", value: model.status.injectorAlive ? "正常" : "未连接", symbol: "network", color: model.status.injectorAlive ? .green : .secondary)
          Divider().padding(.leading, 44)
          StatusRow(title: "运行组件", value: engineVersionLabel, symbol: "shippingbox.fill", color: model.needsSetup ? .orange : .green)
        }
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)) }

        VStack(alignment: .leading, spacing: 12) {
          Text("快速操作")
            .font(.headline)
          HStack(spacing: 10) {
            Button {
              Task { await model.startSkin() }
            } label: {
              Label(primaryActionTitle, systemImage: "play.fill")
            }
            .buttonStyle(.borderedProminent)

            Button {
              Task { await model.pauseSkin() }
            } label: {
              Label("暂停主题", systemImage: "pause.fill")
            }
            .buttonStyle(.bordered)
            .disabled(!model.engine.isInstalled || model.status.session == "paused")

            Button(role: .destructive) {
              Task { await model.restoreOfficialAppearance() }
            } label: {
              Label("恢复官方外观", systemImage: "arrow.uturn.backward")
            }
            .buttonStyle(.bordered)
            .disabled(!model.engine.canRestore)
          }
          .disabled(model.isBusy)
        }

        Divider()

        VStack(alignment: .leading, spacing: 12) {
          Text("维护")
            .font(.headline)
          HStack(spacing: 10) {
            if model.isCodexReady {
              Button {
                Task { await model.installComponents() }
              } label: {
                Label(model.setupButtonTitle, systemImage: "arrow.down.app")
              }
              .buttonStyle(.borderedProminent)
            }

            Button {
              Task { await model.runDiagnostics() }
            } label: {
              Label("运行检查", systemImage: "stethoscope")
            }
            .buttonStyle(.bordered)
            .disabled(!model.engine.canDiagnose)

            Button {
              model.openSupportFolder()
            } label: {
              Label("打开支持文件夹", systemImage: "folder")
            }
            .buttonStyle(.bordered)
          }
          .disabled(model.isBusy)
        }
      }
      .padding(28)
      .frame(maxWidth: 820, alignment: .leading)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(nsColor: .windowBackgroundColor))
  }

  private var sessionColor: Color {
    switch model.status.session {
    case "active": return .green
    case "paused": return .orange
    case "stale", "unknown": return .red
    default: return .secondary
    }
  }

  private var engineVersionLabel: String {
    if !model.engine.isInstalled { return "未安装" }
    if model.needsSetup { return "可更新至 v\(model.engine.bundledVersion)" }
    return "v\(model.engine.installedVersion)"
  }

  private var primaryActionTitle: String {
    switch model.status.session {
    case "paused": return "继续显示"
    case "stale", "unknown": return "修复连接"
    case "active": return "重新启用"
    default: return "启用主题"
    }
  }
}

private struct AboutPrivacyView: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        HStack(spacing: 18) {
          Image(nsImage: NSApplication.shared.applicationIconImage)
            .resizable()
            .interpolation(.high)
            .frame(width: 76, height: 76)
          VStack(alignment: .leading, spacing: 5) {
            Text("Paletide")
              .font(.system(size: 26, weight: .semibold))
            Text("适用于 Codex 的非官方主题工具")
              .font(.subheadline)
              .foregroundStyle(.secondary)
            Text("v\(model.engine.bundledVersion)")
              .font(.caption.monospacedDigit())
              .foregroundStyle(.secondary)
          }
        }

        VStack(alignment: .leading, spacing: 12) {
          Text("隐私与安全")
            .font(.headline)
          VStack(spacing: 0) {
            PrivacyRow(
              title: "图片只保存在本机",
              detail: "导入图片不会由 Paletide 上传。",
              symbol: "externaldrive.fill"
            )
            Divider().padding(.leading, 46)
            PrivacyRow(
              title: "不修改官方应用",
              detail: "不替换 .app、app.asar、签名或账号配置。",
              symbol: "checkmark.shield.fill"
            )
            Divider().padding(.leading, 46)
            PrivacyRow(
              title: "连接仅限当前 Mac",
              detail: "主题连接绑定 127.0.0.1，不对局域网开放。",
              symbol: "lock.shield.fill"
            )
            Divider().padding(.leading, 46)
            PrivacyRow(
              title: "可随时恢复",
              detail: "恢复官方外观后会停止主题会话。",
              symbol: "arrow.uturn.backward.circle.fill"
            )
          }
          .background(Color(nsColor: .controlBackgroundColor))
          .clipShape(RoundedRectangle(cornerRadius: 6))
          .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)) }
        }

        VStack(alignment: .leading, spacing: 12) {
          Text("版本")
            .font(.headline)
          VStack(spacing: 0) {
            StatusRow(title: "应用", value: "v\(model.engine.bundledVersion)", symbol: "macwindow", color: brandColor)
            Divider().padding(.leading, 44)
            StatusRow(
              title: "运行组件",
              value: model.engine.installedVersion.isEmpty ? "未安装" : "v\(model.engine.installedVersion)",
              symbol: "shippingbox.fill",
              color: model.needsSetup ? .orange : .green
            )
            Divider().padding(.leading, 44)
            StatusRow(
              title: "官方桌面端",
              value: model.engine.codexApplicationURL?.lastPathComponent ?? "未找到",
              symbol: "app.fill",
              color: model.isCodexInstalled ? .green : .secondary
            )
          }
          .background(Color(nsColor: .controlBackgroundColor))
          .clipShape(RoundedRectangle(cornerRadius: 6))
          .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)) }
        }

        Divider()

        HStack(spacing: 10) {
          Button { model.openBundledDocument("PRIVACY.md") } label: {
            Label("隐私说明", systemImage: "hand.raised.fill")
          }
          Button { model.openBundledDocument("ASSET_LICENSES.md") } label: {
            Label("素材记录", systemImage: "photo.on.rectangle.angled")
          }
          Button { model.openBundledDocument("THIRD_PARTY_NOTICES.md") } label: {
            Label("第三方声明", systemImage: "doc.text")
          }
        }
        .buttonStyle(.bordered)
      }
      .padding(28)
      .frame(maxWidth: 820, alignment: .leading)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(nsColor: .windowBackgroundColor))
  }
}

private struct PrivacyRow: View {
  let title: String
  let detail: String
  let symbol: String

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      Image(systemName: symbol)
        .foregroundStyle(brandColor)
        .frame(width: 22)
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.system(size: 13, weight: .medium))
        Text(detail)
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      Spacer(minLength: 0)
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 12)
  }
}

private struct StatusRow: View {
  let title: String
  let value: String
  let symbol: String
  let color: Color

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: symbol)
        .foregroundStyle(color)
        .frame(width: 22)
      Text(title)
      Spacer()
      Text(value)
        .foregroundStyle(.secondary)
    }
    .padding(.horizontal, 14)
    .frame(height: 48)
  }
}

private enum ThemePreviewPage: String, CaseIterable, Identifiable {
  case home
  case task

  var id: String { rawValue }

  var title: String {
    switch self {
    case .home: return "首页效果"
    case .task: return "任务页效果"
    }
  }

  var symbol: String {
    switch self {
    case .home: return "house"
    case .task: return "bubble.left.and.bubble.right"
    }
  }
}

private struct ThemePreviewArtwork: View {
  let image: NSImage
  let focus: ThemePreviewFocus

  var body: some View {
    GeometryReader { geometry in
      let container = geometry.size
      let imageRatio = max(0.000_001, image.size.width / image.size.height)
      let containerRatio = max(0.000_001, container.width / container.height)
      let renderedWidth = imageRatio >= containerRatio ? container.height * imageRatio : container.width
      let renderedHeight = imageRatio >= containerRatio ? container.height : container.width / imageRatio
      let originX = (container.width - renderedWidth) * CGFloat(focus.x)
      let originY = (container.height - renderedHeight) * CGFloat(focus.y)

      Image(nsImage: image)
        .resizable()
        .interpolation(.high)
        .frame(width: renderedWidth, height: renderedHeight)
        .position(x: originX + renderedWidth / 2, y: originY + renderedHeight / 2)
    }
    .clipped()
  }
}

private struct ThemeImportPreview: View {
  @Environment(\.colorScheme) private var colorScheme

  let image: NSImage?
  let analysis: ThemeImagePreviewAnalysis?
  let page: ThemePreviewPage
  let appearance: ThemeAppearance
  let safeArea: ThemeSafeArea
  let taskMode: ThemeTaskMode
  let imageAspectRatio: Double
  let automaticFocus: Bool
  let focusX: Double
  let focusY: Double

  var body: some View {
    Group {
      switch page {
      case .home:
        homePreview
      case .task:
        taskPreview
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: 6))
    .overlay {
      RoundedRectangle(cornerRadius: 6)
        .stroke(Color(nsColor: .separatorColor))
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilitySummary)
  }

  private var isLight: Bool {
    switch appearance {
    case .light: return true
    case .dark: return false
    case .auto: return colorScheme == .light
    }
  }

  private var shellBackground: Color {
    isLight ? Color(red: 0.94, green: 0.95, blue: 0.96) : Color(red: 0.075, green: 0.085, blue: 0.105)
  }

  private var panelBackground: Color {
    isLight ? Color.white : Color(red: 0.12, green: 0.13, blue: 0.16)
  }

  private var secondaryPanelBackground: Color {
    isLight ? Color(red: 0.89, green: 0.91, blue: 0.92) : Color(red: 0.17, green: 0.18, blue: 0.21)
  }

  private var foreground: Color { isLight ? .black : .white }

  private var resolvedSafeArea: ThemeSafeArea {
    safeArea.resolved(using: analysis?.safeArea)
  }

  private var effectiveFocus: ThemePreviewFocus {
    safeArea.previewFocus(
      automaticFocus: automaticFocus,
      manualX: focusX,
      manualY: focusY,
      inferredSafeArea: analysis?.safeArea,
      inferredX: analysis?.focusX,
      inferredY: analysis?.focusY
    )
  }

  private var homeContentAlignment: Alignment {
    switch resolvedSafeArea.previewPlacement {
    case .trailing: return .trailing
    case .center, .automatic: return .center
    default: return .leading
    }
  }

  private var homeStackAlignment: HorizontalAlignment {
    switch resolvedSafeArea.previewPlacement {
    case .trailing: return .trailing
    case .center, .automatic: return .center
    default: return .leading
    }
  }

  private var taskStyle: ThemeTaskPreviewStyle {
    taskMode.previewStyle(forAspectRatio: imageAspectRatio)
  }

  @ViewBuilder
  private var previewArtwork: some View {
    if let image {
      ThemePreviewArtwork(image: image, focus: effectiveFocus)
    } else {
      ZStack {
        secondaryPanelBackground
        ProgressView()
          .controlSize(.small)
      }
    }
  }

  private var accessibilitySummary: String {
    let focusSummary = automaticFocus
      ? "自动焦点。"
      : "水平焦点 \(Int((focusX * 100).rounded()))%，垂直焦点 \(Int((focusY * 100).rounded()))%。"
    switch page {
    case .home: return "首页效果预览。\(safeAreaSummary)\(focusSummary)"
    case .task: return "任务页效果预览。\(taskMode.detail(forAspectRatio: imageAspectRatio))\(focusSummary)"
    }
  }

  private var safeAreaSummary: String {
    if safeArea == .auto {
      guard analysis != nil else { return "正在分析首页文字位置。" }
      return "自动推荐为\(resolvedSafeArea.title)。"
    }
    return safeArea.detail
  }

  private var badgeText: String {
    switch page {
    case .home:
      if safeArea == .auto {
        return analysis == nil ? "分析中" : "自动 · \(resolvedSafeArea.title)"
      }
      return safeArea.title
    case .task:
      let result: String
      switch taskStyle {
      case .taskBackground: result = "任务区背景"
      case .topBanner: result = "顶部横幅"
      case .windowBackground: result = "整窗背景"
      case .hidden: result = "仅主题配色"
      }
      return taskMode == .auto ? "自动 · \(result)" : result
    }
  }

  private var homePreview: some View {
    GeometryReader { geometry in
      let sidebarWidth = max(68, geometry.size.width * 0.17)
      ZStack(alignment: .topTrailing) {
        shellBackground
        HStack(spacing: 0) {
          previewSidebar(width: sidebarWidth, translucent: false)
          VStack(spacing: 0) {
            previewTopBar
            VStack(spacing: 10) {
              ZStack {
                previewArtwork
                homeScrim
                homeContent
              }
              .frame(maxWidth: .infinity)
              .frame(height: 154)
              .clipShape(RoundedRectangle(cornerRadius: 5))

              HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { index in
                  VStack(alignment: .leading, spacing: 5) {
                    RoundedRectangle(cornerRadius: 2)
                      .fill(foreground.opacity(0.12))
                      .frame(height: 16)
                    RoundedRectangle(cornerRadius: 2)
                      .fill(foreground.opacity(0.08))
                      .frame(width: CGFloat(42 + index * 7), height: 5)
                  }
                  .padding(8)
                  .frame(maxWidth: .infinity, alignment: .leading)
                  .background(panelBackground.opacity(0.78))
                  .clipShape(RoundedRectangle(cornerRadius: 4))
                }
              }
              Spacer(minLength: 0)
            }
            .padding(11)
          }
        }
        previewBadge
      }
    }
  }

  private var taskPreview: some View {
    GeometryReader { geometry in
      let sidebarWidth = max(68, geometry.size.width * 0.17)
      ZStack(alignment: .topTrailing) {
        shellBackground
        if taskStyle == .windowBackground {
          previewArtwork
          (isLight ? Color.white : Color.black).opacity(isLight ? 0.44 : 0.48)
        }

        HStack(spacing: 0) {
          previewSidebar(width: sidebarWidth, translucent: taskStyle == .windowBackground)
          VStack(spacing: 0) {
            previewTopBar
            ZStack {
              taskSurface
              taskContent
            }
          }
        }
        previewBadge
      }
    }
  }

  private func previewSidebar(width: CGFloat, translucent: Bool) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 6) {
        RoundedRectangle(cornerRadius: 4)
          .fill(brandColor.opacity(0.82))
          .frame(width: 18, height: 18)
        RoundedRectangle(cornerRadius: 2)
          .fill(foreground.opacity(0.28))
          .frame(width: 28, height: 6)
      }
      ForEach(0..<4, id: \.self) { index in
        HStack(spacing: 7) {
          Circle()
            .fill(foreground.opacity(index == 0 ? 0.38 : 0.18))
            .frame(width: 7, height: 7)
          RoundedRectangle(cornerRadius: 2)
            .fill(foreground.opacity(index == 0 ? 0.30 : 0.14))
            .frame(width: CGFloat(28 + index * 4), height: 5)
        }
      }
      Spacer(minLength: 0)
    }
    .padding(.horizontal, 11)
    .padding(.vertical, 13)
    .frame(width: width)
    .frame(maxHeight: .infinity, alignment: .leading)
    .background(panelBackground.opacity(translucent ? 0.72 : 1))
  }

  private var previewTopBar: some View {
    HStack(spacing: 5) {
      Circle().fill(Color.red.opacity(0.65)).frame(width: 6, height: 6)
      Circle().fill(Color.yellow.opacity(0.72)).frame(width: 6, height: 6)
      Circle().fill(Color.green.opacity(0.62)).frame(width: 6, height: 6)
      Spacer()
      RoundedRectangle(cornerRadius: 2)
        .fill(foreground.opacity(0.14))
        .frame(width: 42, height: 5)
    }
    .padding(.horizontal, 10)
    .frame(height: 27)
    .background(panelBackground.opacity(taskStyle == .windowBackground ? 0.70 : 0.96))
  }

  @ViewBuilder
  private var homeScrim: some View {
    let scrim = isLight ? Color.white : Color.black
    switch resolvedSafeArea.previewPlacement {
    case .leading:
      LinearGradient(
        colors: [scrim.opacity(0.82), scrim.opacity(0.50), .clear],
        startPoint: .leading,
        endPoint: .trailing
      )
    case .trailing:
      LinearGradient(
        colors: [.clear, scrim.opacity(0.50), scrim.opacity(0.82)],
        startPoint: .leading,
        endPoint: .trailing
      )
    case .center, .automatic:
      RadialGradient(
        colors: [scrim.opacity(0.76), scrim.opacity(0.28), .clear],
        center: .center,
        startRadius: 0,
        endRadius: 190
      )
    case .unreserved:
      scrim.opacity(isLight ? 0.34 : 0.26)
    }
  }

  private var homeContent: some View {
    VStack(alignment: homeStackAlignment, spacing: 7) {
      Circle()
        .fill(foreground.opacity(0.82))
        .frame(width: 18, height: 18)
      RoundedRectangle(cornerRadius: 2)
        .fill(foreground.opacity(0.86))
        .frame(width: 92, height: 9)
      RoundedRectangle(cornerRadius: 2)
        .fill(foreground.opacity(0.54))
        .frame(width: 118, height: 6)
      RoundedRectangle(cornerRadius: 4)
        .fill(brandColor.opacity(0.88))
        .frame(width: 66, height: 17)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: homeContentAlignment)
    .padding(.horizontal, 18)
  }

  @ViewBuilder
  private var taskSurface: some View {
    switch taskStyle {
    case .windowBackground:
      (isLight ? Color.white : Color.black).opacity(isLight ? 0.24 : 0.32)
    case .taskBackground:
      ZStack {
        previewArtwork
        taskShade
      }
    case .topBanner:
      GeometryReader { geometry in
        ZStack(alignment: .top) {
          shellBackground
          ZStack {
            previewArtwork
            taskShade
          }
          .frame(height: geometry.size.height * 0.47)
          .clipped()
        }
      }
    case .hidden:
      shellBackground
    }
  }

  @ViewBuilder
  private var taskShade: some View {
    let shade = isLight ? Color.white : Color.black
    switch resolvedSafeArea.previewPlacement {
    case .trailing:
      LinearGradient(
        colors: [.clear, shade.opacity(0.44), shade.opacity(0.72)],
        startPoint: .leading,
        endPoint: .trailing
      )
    case .center, .automatic:
      RadialGradient(
        colors: [shade.opacity(0.54), shade.opacity(0.24)],
        center: .center,
        startRadius: 0,
        endRadius: 220
      )
    default:
      LinearGradient(
        colors: [shade.opacity(0.72), shade.opacity(0.42), .clear],
        startPoint: .leading,
        endPoint: .trailing
      )
    }
  }

  private var taskContent: some View {
    VStack(spacing: 9) {
      HStack {
        RoundedRectangle(cornerRadius: 5)
          .fill(panelBackground.opacity(0.88))
          .frame(width: 126, height: 28)
        Spacer()
      }
      HStack {
        Spacer()
        RoundedRectangle(cornerRadius: 5)
          .fill(secondaryPanelBackground.opacity(0.90))
          .frame(width: 104, height: 24)
      }
      HStack {
        RoundedRectangle(cornerRadius: 5)
          .fill(panelBackground.opacity(0.88))
          .frame(width: 148, height: 36)
        Spacer()
      }
      Spacer(minLength: 0)
      RoundedRectangle(cornerRadius: 7)
        .fill(panelBackground.opacity(0.94))
        .overlay {
          RoundedRectangle(cornerRadius: 7)
            .stroke(foreground.opacity(0.16))
        }
        .frame(height: 31)
    }
    .padding(13)
  }

  private var previewBadge: some View {
    Text(badgeText)
      .font(.caption2.weight(.semibold))
      .foregroundStyle(foreground.opacity(0.92))
      .padding(.horizontal, 8)
      .padding(.vertical, 5)
      .background(panelBackground.opacity(0.86))
      .clipShape(RoundedRectangle(cornerRadius: 4))
      .padding(9)
  }
}

private struct SettingHelpText: View {
  let text: String

  var body: some View {
    HStack(alignment: .top, spacing: 6) {
      Image(systemName: "info.circle.fill")
        .font(.caption)
        .foregroundStyle(brandColor)
      Text(text)
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(minHeight: 32, alignment: .topLeading)
  }
}

private struct ImportThemeSheet: View {
  @EnvironmentObject private var model: AppModel
  @Environment(\.dismiss) private var dismiss
  let selection: ImportSelection

  @State private var name: String
  @State private var appearance: ThemeAppearance = .auto
  @State private var safeArea: ThemeSafeArea = .auto
  @State private var taskMode: ThemeTaskMode = .auto
  @State private var previewPage: ThemePreviewPage = .home
  @State private var automaticFocus = true
  @State private var focusX = 0.5
  @State private var focusY = 0.5
  @State private var previewAsset: ThemeImagePreviewAsset?
  private let imageAspectRatio: Double

  init(selection: ImportSelection) {
    self.selection = selection
    imageAspectRatio = themeImageAspectRatio(at: selection.imageURL) ?? (16.0 / 9.0)
    let suggested = selection.imageURL.deletingPathExtension().lastPathComponent
    _name = State(initialValue: suggested.isEmpty ? "我的主题" : suggested)
  }

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Text("自定义主题")
          .font(.system(size: 19, weight: .semibold))
        Spacer()
        Label("仅保存在本机", systemImage: "lock.fill")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      .padding(20)

      Divider()

      ScrollView {
        HStack(alignment: .top, spacing: 24) {
          VStack(alignment: .leading, spacing: 10) {
            Picker("预览页面", selection: $previewPage) {
              ForEach(ThemePreviewPage.allCases) { option in
                Label(option.title, systemImage: option.symbol).tag(option)
              }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            ThemeImportPreview(
              image: previewAsset?.image,
              analysis: previewAsset?.analysis,
              page: previewPage,
              appearance: appearance,
              safeArea: safeArea,
              taskMode: taskMode,
              imageAspectRatio: imageAspectRatio,
              automaticFocus: automaticFocus,
              focusX: focusX,
              focusY: focusY
            )
            .frame(width: 480, height: 270)
            .animation(.easeInOut(duration: 0.16), value: previewPage)
            .animation(.easeInOut(duration: 0.16), value: safeArea)
            .animation(.easeInOut(duration: 0.16), value: taskMode)

            Label(selection.imageURL.lastPathComponent, systemImage: "photo")
              .font(.caption)
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
          .frame(width: 480, alignment: .leading)

          VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
              FieldLabel("主题名称")
              TextField("主题名称", text: $name)
                .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 6) {
              FieldLabel("外观")
              Picker("外观", selection: $appearance) {
                ForEach(ThemeAppearance.allCases) { option in Text(option.title).tag(option) }
              }
              .pickerStyle(.segmented)
              .labelsHidden()
              SettingHelpText(text: appearance.detail)
            }

            VStack(alignment: .leading, spacing: 6) {
              FieldLabel("首页文字位置")
              Picker("首页文字位置", selection: $safeArea) {
                ForEach(ThemeSafeArea.allCases) { option in Text(option.title).tag(option) }
              }
              .pickerStyle(.segmented)
              .labelsHidden()
              SettingHelpText(text: safeAreaHelpText)
            }

            VStack(alignment: .leading, spacing: 6) {
              FieldLabel("任务页背景")
              Picker("任务页背景", selection: $taskMode) {
                ForEach(ThemeTaskMode.allCases) { option in Text(option.title).tag(option) }
              }
              .pickerStyle(.segmented)
              .labelsHidden()
              SettingHelpText(text: taskMode.detail(forAspectRatio: imageAspectRatio))
            }

            Toggle("自动识别画面焦点", isOn: $automaticFocus)
            if !automaticFocus {
              VStack(spacing: 8) {
                HStack {
                  Text(horizontalFocusLocked ? "水平（由位置决定）" : "水平")
                    .font(.caption)
                    .frame(width: 104, alignment: .leading)
                  Slider(value: $focusX, in: 0...1)
                    .disabled(horizontalFocusLocked)
                    .accessibilityLabel("水平焦点")
                    .accessibilityValue("\(Int((focusX * 100).rounded()))%")
                }
                HStack {
                  Text("垂直")
                    .font(.caption)
                    .frame(width: 104, alignment: .leading)
                  Slider(value: $focusY, in: 0...1)
                    .accessibilityLabel("垂直焦点")
                    .accessibilityValue("\(Int((focusY * 100).rounded()))%")
                }
                if horizontalFocusLocked {
                  Text("靠左或靠右会固定横向裁切；仍可调整垂直焦点。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
              }
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
      }

      Divider()
      HStack {
        Button("取消") {
          model.pendingImport = nil
          dismiss()
        }
        .keyboardShortcut(.cancelAction)
        .disabled(model.isBusy)
        Label("请仅使用你有权使用的图片", systemImage: "checkmark.shield")
          .font(.caption)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
        Spacer()
        Button {
          let options = ThemeImportOptions(
            name: name,
            appearance: appearance,
            safeArea: safeArea,
            taskMode: taskMode,
            focusX: automaticFocus ? nil : focusX,
            focusY: automaticFocus ? nil : focusY
          )
          Task { await model.importTheme(from: selection, options: options) }
        } label: {
          Label("导入并应用", systemImage: "checkmark")
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)
        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.isBusy)
      }
      .padding(16)
    }
    .frame(width: 920, height: 550)
    .onChange(of: safeArea) { _ in previewPage = .home }
    .onChange(of: taskMode) { _ in previewPage = .task }
    .task(id: selection.imageURL.path) {
      previewAsset = await loadThemeImagePreviewAsset(at: selection.imageURL)
    }
    .interactiveDismissDisabled(model.isBusy)
    .overlay {
      if model.isBusy {
        BusyOverlay(title: model.operationTitle) { model.cancelCurrentOperation() }
      }
    }
  }

  private var resolvedSafeArea: ThemeSafeArea {
    safeArea.resolved(using: previewAsset?.analysis.safeArea)
  }

  private var horizontalFocusLocked: Bool {
    resolvedSafeArea == .left || resolvedSafeArea == .right
  }

  private var safeAreaHelpText: String {
    guard safeArea == .auto else { return safeArea.detail }
    guard previewAsset != nil else { return "正在分析图片，完成后会显示预计的首页文字位置。" }
    let position: String
    switch resolvedSafeArea {
    case .left: position = "左侧"
    case .right: position = "右侧"
    default: position = "中间"
    }
    return "自动推荐：预计将首页文字放在\(position)；应用时会再次分析。"
  }
}

private struct FieldLabel: View {
  let text: String
  init(_ text: String) { self.text = text }
  var body: some View {
    Text(text)
      .font(.caption.weight(.medium))
      .foregroundStyle(.secondary)
  }
}

private struct DiagnosticsSheet: View {
  @Environment(\.dismiss) private var dismiss
  let text: String
  let onExport: () -> Void

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Text("运行检查")
          .font(.headline)
        Spacer()
        Button(action: onExport) {
          Label("导出", systemImage: "square.and.arrow.down")
        }
        .buttonStyle(.bordered)
        Button {
          NSPasteboard.general.clearContents()
          NSPasteboard.general.setString(text, forType: .string)
        } label: {
          Label("复制", systemImage: "doc.on.doc")
        }
        .buttonStyle(.bordered)
      }
      .padding(16)
      Divider()
      ScrollView {
        Text(text)
          .font(.system(size: 12, design: .monospaced))
          .textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(16)
      }
      Divider()
      HStack {
        Spacer()
        Button("完成") { dismiss() }
          .keyboardShortcut(.defaultAction)
      }
      .padding(14)
    }
    .frame(width: 680, height: 480)
  }
}

private struct BusyOverlay: View {
  let title: String
  let onCancel: () -> Void

  var body: some View {
    ZStack {
      Color.black.opacity(0.16)
        .ignoresSafeArea()
      HStack(spacing: 12) {
        ProgressView()
          .controlSize(.small)
        Text(title)
          .font(.system(size: 13, weight: .medium))
        Divider()
          .frame(height: 18)
        Button("取消", action: onCancel)
          .buttonStyle(.borderless)
      }
      .padding(.horizontal, 14)
      .frame(height: 48)
      .background(.regularMaterial)
      .clipShape(RoundedRectangle(cornerRadius: 6))
      .shadow(color: .black.opacity(0.16), radius: 18, y: 7)
    }
  }
}

private struct ToastView: View {
  let message: String

  var body: some View {
    Label(message, systemImage: "checkmark.circle.fill")
      .font(.system(size: 13, weight: .medium))
      .foregroundStyle(.primary)
      .padding(.horizontal, 14)
      .frame(height: 38)
      .background(.regularMaterial)
      .clipShape(Capsule())
      .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
  }
}

struct MenuBarView: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    Button {
      model.showMainWindow()
    } label: {
      Label("打开主题助手", systemImage: "macwindow")
    }

    Divider()

    Text(model.status.themeName.isEmpty ? "当前：未设置" : "当前：\(model.status.themeName)")
    ForEach(model.themes.prefix(6)) { theme in
      Button {
        Task { await model.applyTheme(theme) }
      } label: {
        if model.activeThemeID == theme.metadataID {
          Label(theme.name, systemImage: "checkmark")
        } else {
          Text(theme.name)
        }
      }
    }

    Divider()

    Button {
      Task { await model.startSkin() }
    } label: {
      Label("启用主题", systemImage: "play.fill")
    }
    Button {
      Task { await model.pauseSkin() }
    } label: {
      Label("暂停主题", systemImage: "pause.fill")
    }
    .disabled(!model.engine.isInstalled)
    Button {
      Task { await model.restoreOfficialAppearance() }
    } label: {
      Label("恢复官方外观", systemImage: "arrow.uturn.backward")
    }
    .disabled(!model.engine.isInstalled)

    Divider()
    Button("退出主题助手") { NSApp.terminate(nil) }
  }
}
