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
      Alert(
        title: Text(notice.title),
        message: Text(notice.message),
        dismissButton: .default(Text("好"))
      )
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

private struct ImportThemeSheet: View {
  @EnvironmentObject private var model: AppModel
  @Environment(\.dismiss) private var dismiss
  let selection: ImportSelection

  @State private var name: String
  @State private var appearance: ThemeAppearance = .auto
  @State private var safeArea: ThemeSafeArea = .auto
  @State private var taskMode: ThemeTaskMode = .auto
  @State private var automaticFocus = true
  @State private var focusX = 0.5
  @State private var focusY = 0.5

  init(selection: ImportSelection) {
    self.selection = selection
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

      HStack(alignment: .top, spacing: 24) {
        VStack(alignment: .leading, spacing: 10) {
          ZStack(alignment: safeAreaAlignment) {
            ThemeImage(url: selection.imageURL)
              .frame(width: 420, height: 236)
              .clipped()

            if safeArea != .auto && safeArea != .none {
              Rectangle()
                .fill(.ultraThinMaterial)
                .frame(width: safeArea == .center ? 180 : 190)
                .overlay {
                  Image(systemName: "text.alignleft")
                    .font(.system(size: 22))
                    .foregroundStyle(.secondary)
                }
            }
          }
          .clipShape(RoundedRectangle(cornerRadius: 6))
          .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)) }

          Text(selection.imageURL.lastPathComponent)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }

        VStack(alignment: .leading, spacing: 16) {
          FieldLabel("主题名称")
          TextField("主题名称", text: $name)
            .textFieldStyle(.roundedBorder)

          FieldLabel("外观")
          Picker("外观", selection: $appearance) {
            ForEach(ThemeAppearance.allCases) { option in Text(option.title).tag(option) }
          }
          .pickerStyle(.segmented)
          .labelsHidden()

          HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
              FieldLabel("内容位置")
              Picker("内容位置", selection: $safeArea) {
                ForEach(ThemeSafeArea.allCases) { option in Text(option.title).tag(option) }
              }
              .labelsHidden()
            }
            VStack(alignment: .leading, spacing: 6) {
              FieldLabel("任务页")
              Picker("任务页", selection: $taskMode) {
                ForEach(ThemeTaskMode.allCases) { option in Text(option.title).tag(option) }
              }
              .labelsHidden()
            }
          }

          Toggle("自动识别画面焦点", isOn: $automaticFocus)
          if !automaticFocus {
            VStack(spacing: 8) {
              HStack {
                Text("水平")
                  .font(.caption)
                  .frame(width: 34, alignment: .leading)
                Slider(value: $focusX, in: 0...1)
              }
              HStack {
                Text("垂直")
                  .font(.caption)
                  .frame(width: 34, alignment: .leading)
                Slider(value: $focusY, in: 0...1)
              }
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(20)

      Spacer(minLength: 0)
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
          .lineLimit(1)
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
    .frame(width: 790, height: automaticFocus ? 485 : 545)
    .interactiveDismissDisabled(model.isBusy)
    .overlay {
      if model.isBusy {
        BusyOverlay(title: model.operationTitle) { model.cancelCurrentOperation() }
      }
    }
  }

  private var safeAreaAlignment: Alignment {
    switch safeArea {
    case .left: return .leading
    case .right: return .trailing
    default: return .center
    }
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
