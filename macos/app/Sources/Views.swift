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
        case .license:
          LicenseManagementView()
        case .system:
          SystemStatusView()
        case .about:
          AboutUpdatesView()
        }
      }
      .environmentObject(model)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .safeAreaInset(edge: .top, spacing: 0) {
      if model.shouldShowUpdateBanner {
        UpdateBanner()
          .environmentObject(model)
      }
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
          Task {
            if model.selectedSection == .license {
              await model.refreshLicenseManually()
            } else if model.selectedSection == .about {
              await model.checkForUpdates()
            } else {
              await model.refresh()
            }
          }
        } label: {
          Image(systemName: "arrow.clockwise")
        }
        .disabled(
          model.isBusy || (model.selectedSection == .about && model.isCheckingForUpdates)
        )
        .help(model.selectedSection == .about ? "检查更新" : "刷新")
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
        BusyOverlay(
          title: model.operationTitle,
          onCancel: model.canCancelOperation ? { model.cancelCurrentOperation() } : nil
        )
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
    if notice.action == .manageLicense {
      return Alert(
        title: Text(notice.title),
        message: Text(notice.message),
        primaryButton: .default(Text("打开授权管理")) {
          model.selectedSection = .license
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

private struct LicenseManagementView: View {
  @EnvironmentObject private var model: AppModel
  @State private var licenseKey = ""
  @State private var revealsKey = false

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        HStack(alignment: .top, spacing: 16) {
          Image(systemName: statusSymbol)
            .font(.system(size: 30, weight: .medium))
            .foregroundStyle(statusColor)
            .frame(width: 48, height: 48)
            .background(statusColor.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 6))

          VStack(alignment: .leading, spacing: 4) {
            Text("授权管理")
              .font(.system(size: 24, weight: .semibold))
            Text(statusTitle)
              .font(.system(size: 14, weight: .medium))
              .foregroundStyle(statusColor)
            Text(model.licenseState.message)
              .font(.subheadline)
              .foregroundStyle(.secondary)
          }
          Spacer(minLength: 0)
        }

        if !model.licenseState.authorized {
          activationSection
        }

        if model.licenseCleanupNeedsRestart {
          HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
              .font(.system(size: 18))
              .foregroundStyle(.orange)
              .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
              Text("需要重启 Codex 完成主题移除")
                .font(.system(size: 14, weight: .semibold))
              Text("当前本地连接无法安全移除旧主题。请先确认没有未发送的输入。")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button("恢复并重启") {
              Task { await model.restoreOfficialAppearance() }
            }
            .buttonStyle(.borderedProminent)
          }
          .padding(.horizontal, 16)
          .frame(minHeight: 62)
          .background(Color(nsColor: .controlBackgroundColor))
          .clipShape(RoundedRectangle(cornerRadius: 6))
          .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color.orange.opacity(0.5)) }
        }

        VStack(alignment: .leading, spacing: 12) {
          Text("授权状态")
            .font(.headline)
          VStack(spacing: 0) {
            StatusRow(
              title: "当前状态",
              value: statusTitle,
              symbol: statusSymbol,
              color: statusColor
            )
            Divider().padding(.leading, 44)
            StatusRow(
              title: "授权码",
              value: model.licenseState.maskedKey.isEmpty ? "未保存" : model.licenseState.maskedKey,
              symbol: "key.fill",
              color: brandColor
            )
            Divider().padding(.leading, 44)
            StatusRow(
              title: "有效期",
              value: formatted(model.licenseState.licenseExpiresAt, fallback: expiryFallback),
              symbol: "calendar.badge.clock",
              color: .secondary
            )
            Divider().padding(.leading, 44)
            StatusRow(
              title: "上次在线校验",
              value: formatted(model.licenseState.lastCheckedAt, fallback: "尚未校验"),
              symbol: "checkmark.shield",
              color: .secondary
            )
            Divider().padding(.leading, 44)
            StatusRow(
              title: "在线租约至",
              value: formatted(onlineLeaseDate, fallback: licenseDateFallback),
              symbol: "arrow.triangle.2.circlepath",
              color: .secondary
            )
            Divider().padding(.leading, 44)
            StatusRow(
              title: "断网可用至",
              value: formatted(offlineDeadline, fallback: licenseDateFallback),
              symbol: "wifi.slash",
              color: model.licenseState.status == .offlineGrace ? .orange : .secondary
            )
          }
          .background(Color(nsColor: .controlBackgroundColor))
          .clipShape(RoundedRectangle(cornerRadius: 6))
          .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)) }
        }

        VStack(alignment: .leading, spacing: 12) {
          Text("本机设备")
            .font(.headline)
          HStack(spacing: 12) {
            Image(systemName: "desktopcomputer")
              .foregroundStyle(brandColor)
              .frame(width: 22)
            VStack(alignment: .leading, spacing: 3) {
              Text("匿名设备 ID")
                .font(.system(size: 13, weight: .medium))
              Text(model.licenseState.installationID.isEmpty ? "正在生成" : model.licenseState.installationID)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            }
            Spacer(minLength: 8)
            Button {
              model.copyInstallationID()
            } label: {
              Image(systemName: "doc.on.doc")
            }
            .buttonStyle(.borderless)
            .disabled(model.licenseState.installationID.isEmpty)
            .help("复制匿名设备 ID")
          }
          .padding(.horizontal, 14)
          .frame(minHeight: 58)
          .background(Color(nsColor: .controlBackgroundColor))
          .clipShape(RoundedRectangle(cornerRadius: 6))
          .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)) }
          Text("匿名 ID 由这台 Mac 的系统标识单向派生，会稳定识别同一台 Mac，但不会上传原始硬件序列号。可绑定设备数量以购买的授权为准。")
            .font(.caption)
            .foregroundStyle(.secondary)
        }

        HStack(spacing: 10) {
          if !model.licenseState.maskedKey.isEmpty {
            Button {
              Task { await model.refreshLicenseManually() }
            } label: {
              Label("刷新授权", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)

          }
          if canClearLocalLicense {
            Button(role: .destructive) {
              Task { await model.clearLocalLicense() }
            } label: {
              Label("移除本机授权", systemImage: "trash")
            }
            .buttonStyle(.bordered)
          }
        }
        .disabled(model.isBusy)

        if canClearLocalLicense {
          Text("移除本机授权不会释放服务器上的设备名额。更换 Mac 前，请联系销售方释放旧设备。")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }
      .padding(28)
      .frame(maxWidth: 820, alignment: .leading)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(nsColor: .windowBackgroundColor))
    .onChange(of: model.licenseState.authorized) { authorized in
      if authorized { licenseKey = "" }
    }
  }

  private var activationSection: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("激活 Paletide")
        .font(.headline)
      Text("首次激活需要联网。授权码校验成功后会保存在 macOS 钥匙串中。")
        .font(.subheadline)
        .foregroundStyle(.secondary)

      HStack(spacing: 8) {
        Group {
          if revealsKey {
            TextField("输入 PALE- 开头的授权码", text: $licenseKey)
          } else {
            SecureField("输入 PALE- 开头的授权码", text: $licenseKey)
          }
        }
        .textFieldStyle(.roundedBorder)
        .onSubmit { activate() }

        Button {
          revealsKey.toggle()
        } label: {
          Image(systemName: revealsKey ? "eye.slash" : "eye")
        }
        .help(revealsKey ? "隐藏授权码" : "显示授权码")

        Button {
          if let value = NSPasteboard.general.string(forType: .string) {
            licenseKey = value.trimmingCharacters(in: .whitespacesAndNewlines)
          }
        } label: {
          Image(systemName: "doc.on.clipboard")
        }
        .help("粘贴授权码")

        Button("激活") { activate() }
          .buttonStyle(.borderedProminent)
          .disabled(licenseKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
      .disabled(model.isBusy)
    }
    .padding(16)
    .background(Color(nsColor: .controlBackgroundColor))
    .clipShape(RoundedRectangle(cornerRadius: 6))
    .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)) }
  }

  private func activate() {
    let key = licenseKey
    guard !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !model.isBusy else { return }
    Task { await model.activateLicense(key) }
  }

  private func formatted(_ date: Date?, fallback: String) -> String {
    guard let date else { return fallback }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    return formatter.string(from: date)
  }

  private var expiryFallback: String {
    if model.licenseState.maskedKey.isEmpty { return "未提供" }
    return model.licenseState.authorized ? "长期有效" : "以授权记录为准"
  }

  private var canClearLocalLicense: Bool {
    !model.licenseState.maskedKey.isEmpty || model.licenseState.status == .storageError
  }

  private var onlineLeaseDate: Date? {
    model.licenseState.authorized ? model.licenseState.onlineLeaseExpiresAt : nil
  }

  private var offlineDeadline: Date? {
    model.licenseState.offlineAvailableUntil
  }

  private var licenseDateFallback: String {
    if model.licenseState.authorized { return "待联网后确定" }
    if model.licenseState.status == .notActivated && model.licenseState.maskedKey.isEmpty {
      return "激活后显示"
    }
    if model.licenseState.status == .verificationRequired
      || model.licenseState.status == .unreachable {
      return "需要联网校验"
    }
    return "当前授权不可用"
  }

  private var statusTitle: String {
    switch model.licenseState.status {
    case .notActivated: return "未激活"
    case .verificationRequired: return "需要联网验证"
    case .active: return "已激活"
    case .offlineGrace: return "离线可用"
    case .revoked: return "授权已停用"
    case .expired: return "授权已过期"
    case .invalid: return "授权码无效"
    case .deviceLimit: return "设备数量已达上限"
    case .unreachable: return "无法联系授权服务"
    case .serverRejected: return "授权请求被拒绝"
    case .invalidResponse: return "授权响应异常"
    case .storageError: return "无法保存授权"
    }
  }

  private var statusSymbol: String {
    switch model.licenseState.status {
    case .active: return "checkmark.shield.fill"
    case .offlineGrace: return "wifi.slash"
    case .notActivated, .verificationRequired: return "key.fill"
    case .expired: return "clock.badge.exclamationmark.fill"
    case .deviceLimit: return "laptopcomputer.and.iphone"
    default: return "exclamationmark.shield.fill"
    }
  }

  private var statusColor: Color {
    switch model.licenseState.status {
    case .active: return .green
    case .offlineGrace, .verificationRequired, .unreachable: return .orange
    case .notActivated: return .secondary
    default: return .red
    }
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
        HStack(spacing: 8) {
          Label(section.title, systemImage: section.symbol)
          Spacer(minLength: 0)
          if section == .about && model.updateState.isUpdateAvailable {
            Circle()
              .fill(brandColor)
              .frame(width: 7, height: 7)
              .accessibilityLabel("有可用更新")
          }
        }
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
        Text(model.isCodexReady ? model.componentSetupState.promptTitle : setupTitle)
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
    if model.isCodexReady { return model.componentSetupState.bannerMessage }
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
        ThemeImage(
          url: theme.imageURL,
          focus: theme.previewFocus,
          zoom: theme.previewZoom,
          revision: theme.modifiedAt.timeIntervalSinceReferenceDate
        )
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
  let focus: ThemePreviewFocus
  let zoom: Double
  var revision: TimeInterval = 0

  var body: some View {
    Group {
      if let image {
        ThemePreviewArtwork(image: image, focus: focus, zoom: zoom)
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
            .disabled(!model.engine.canPause || model.status.session == "paused")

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

private struct AboutUpdatesView: View {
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
            Text("v\(model.updateState.currentVersion)")
              .font(.caption.monospacedDigit())
              .foregroundStyle(.secondary)
          }
        }

        VStack(alignment: .leading, spacing: 12) {
          HStack {
            Text("软件更新")
              .font(.headline)
            Spacer(minLength: 12)
            Button {
              Task { await model.checkForUpdates() }
            } label: {
              Label("检查更新", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)
            .disabled(model.isCheckingForUpdates)
          }

          VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
              Group {
                if model.isCheckingForUpdates {
                  ProgressView()
                    .controlSize(.small)
                } else {
                  Image(systemName: updateSymbol)
                    .foregroundStyle(updateColor)
                }
              }
              .frame(width: 22, height: 22)

              VStack(alignment: .leading, spacing: 3) {
                Text(updateTitle)
                  .font(.system(size: 14, weight: .semibold))
                Text(model.updateState.message)
                  .font(.caption)
                  .foregroundStyle(.secondary)
              }
              Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)

            Divider().padding(.leading, 44)
            StatusRow(
              title: "当前版本",
              value: "v\(model.updateState.currentVersion)",
              symbol: "macwindow",
              color: brandColor
            )
            Divider().padding(.leading, 44)
            StatusRow(
              title: "最新版本",
              value: model.updateState.latestVersion.map { "v\($0)" } ?? "待检查",
              symbol: "arrow.down.circle",
              color: model.updateState.isUpdateAvailable ? brandColor : .secondary
            )
            Divider().padding(.leading, 44)
            StatusRow(
              title: "上次检查",
              value: formattedCheckDate,
              symbol: "clock",
              color: .secondary
            )

            if model.updateState.isUpdateAvailable {
              Divider().padding(.leading, 44)
              HStack(alignment: .center, spacing: 12) {
                Image(systemName: "arrow.down.app.fill")
                  .foregroundStyle(brandColor)
                  .frame(width: 22)
                VStack(alignment: .leading, spacing: 3) {
                  Text("下载 DMG 后手动安装")
                    .font(.system(size: 13, weight: .medium))
                  Text("打开 DMG，将 Paletide 拖入“应用程序”并选择替换。若 macOS 拦截，请在“隐私与安全性”中点“仍要打开”。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Button {
                  model.openUpdateDownload()
                } label: {
                  Label("下载更新", systemImage: "arrow.down.circle.fill")
                }
                .buttonStyle(.borderedProminent)
              }
              .padding(.horizontal, 14)
              .padding(.vertical, 12)
            }
          }
          .background(Color(nsColor: .controlBackgroundColor))
          .clipShape(RoundedRectangle(cornerRadius: 6))
          .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)) }

          Text("Paletide 只打开固定的 GitHub 最新版 DMG 下载地址，不会自动下载、执行安装包或替换应用。")
            .font(.caption)
            .foregroundStyle(.secondary)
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
              title: "授权校验使用加密连接",
              detail: "授权码存在钥匙串；校验时发送授权码、匿名设备 ID、产品与版本信息。",
              symbol: "key.fill"
            )
            Divider().padding(.leading, 46)
            PrivacyRow(
              title: "更新检查不包含个人内容",
              detail: "仅向 GitHub 请求公开 Release 信息，不发送授权码、设备 ID、主题或对话。",
              symbol: "network"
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
          Text("版本与组件")
            .font(.headline)
          VStack(spacing: 0) {
            StatusRow(
              title: "应用",
              value: "v\(model.updateState.currentVersion)",
              symbol: "macwindow",
              color: brandColor
            )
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

  private var updateTitle: String {
    if model.isCheckingForUpdates { return "正在检查更新" }
    if model.updateState.isUpdateAvailable { return "有新版本可用" }
    switch model.updateState.phase {
    case .idle: return "检查 Paletide 更新"
    case .failed: return "检查未完成"
    case .completed: return "已是最新版本"
    case .checking: return "正在检查更新"
    }
  }

  private var updateSymbol: String {
    if model.updateState.isUpdateAvailable { return "arrow.down.circle.fill" }
    switch model.updateState.phase {
    case .idle: return "arrow.triangle.2.circlepath.circle"
    case .failed: return "exclamationmark.triangle.fill"
    case .completed: return "checkmark.circle.fill"
    case .checking: return "arrow.triangle.2.circlepath.circle"
    }
  }

  private var updateColor: Color {
    if model.updateState.isUpdateAvailable { return brandColor }
    switch model.updateState.phase {
    case .failed: return .orange
    case .completed: return .green
    case .idle, .checking: return .secondary
    }
  }

  private var formattedCheckDate: String {
    guard let date = model.updateState.lastCheckedAt else { return "尚未成功检查" }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    return formatter.string(from: date)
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
        .lineLimit(1)
      Spacer(minLength: 8)
      Text(value)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .truncationMode(.middle)
        .multilineTextAlignment(.trailing)
        .layoutPriority(1)
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 10)
    .frame(minHeight: 48)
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

private struct ThemeArtworkDraft {
  let role: ThemeArtworkRole
  var imageURL: URL
  var previewAsset: ThemeImagePreviewAsset?
  var automaticFocus = true
  var focusX = 0.5
  var focusY = 0.5
  var zoom = 1.0

  var effectiveFocus: ThemePreviewFocus {
    ThemeArtworkFocus.resolve(
      automaticFocus: automaticFocus,
      manualFocus: ThemePreviewFocus(x: focusX, y: focusY),
      analyzedFocus: previewAsset.map {
        ThemePreviewFocus(x: $0.analysis.focusX, y: $0.analysis.focusY)
      }
    )
  }

  var aspectRatio: Double {
    guard let size = previewAsset?.image.size, size.width > 0, size.height > 0 else {
      return role.previewAspectRatio
    }
    return Double(size.width / size.height)
  }

  var importArtwork: ThemeImportArtwork {
    ThemeImportArtwork(
      imageURL: imageURL,
      automaticFocus: automaticFocus,
      manualFocus: ThemePreviewFocus(x: focusX, y: focusY),
      analyzedFocus: previewAsset.map {
        ThemePreviewFocus(x: $0.analysis.focusX, y: $0.analysis.focusY)
      },
      zoom: zoom
    )
  }
}

private struct ThemeArtworkPreview {
  let image: NSImage?
  let analysis: ThemeImagePreviewAnalysis?
  let focus: ThemePreviewFocus
  let aspectRatio: Double
  let zoom: Double
}

private struct ThemePreviewArtwork: View {
  let image: NSImage
  let focus: ThemePreviewFocus
  let zoom: Double

  var body: some View {
    GeometryReader { geometry in
      let layout = ThemeCropMath.cover(
        imageWidth: Double(image.size.width),
        imageHeight: Double(image.size.height),
        containerWidth: Double(geometry.size.width),
        containerHeight: Double(geometry.size.height),
        zoom: zoom
      )
      let origin = layout.origin(for: focus)

      Image(nsImage: image)
        .resizable()
        .interpolation(.high)
        .frame(width: layout.renderedWidth, height: layout.renderedHeight)
        .position(
          x: origin.x + layout.renderedWidth / 2,
          y: origin.y + layout.renderedHeight / 2
        )
    }
    .clipped()
  }
}

private struct ThemeCropEditor: View {
  let image: NSImage?
  let focus: ThemePreviewFocus
  let zoom: Double
  let accessibilityName: String
  let onFocusChanged: (ThemePreviewFocus) -> Void

  @State private var dragStartFocus: ThemePreviewFocus?

  var body: some View {
    GeometryReader { geometry in
      ZStack {
        Color(nsColor: .underPageBackgroundColor)
        if let image {
          ThemePreviewArtwork(image: image, focus: focus, zoom: zoom)
          cropGrid
        } else {
          ProgressView()
            .controlSize(.small)
        }
      }
      .contentShape(Rectangle())
      .gesture(dragGesture(in: geometry.size))
    }
    .clipped()
    .overlay {
      RoundedRectangle(cornerRadius: 5)
        .stroke(Color(nsColor: .separatorColor))
    }
    .clipShape(RoundedRectangle(cornerRadius: 5))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(accessibilityName)显示区域")
    .accessibilityValue(
      "缩放 \(Int((zoom * 100).rounded()))%，水平 \(Int((focus.x * 100).rounded()))%，垂直 \(Int((focus.y * 100).rounded()))%"
    )
    .accessibilityHint("拖动画面调整裁切位置。")
    .accessibilityAction(named: "显示更上方区域") {
      adjustFocus(horizontalDelta: 0, verticalDelta: -0.05)
    }
    .accessibilityAction(named: "显示更下方区域") {
      adjustFocus(horizontalDelta: 0, verticalDelta: 0.05)
    }
    .accessibilityAction(named: "显示更左侧区域") {
      adjustFocus(horizontalDelta: -0.05, verticalDelta: 0)
    }
    .accessibilityAction(named: "显示更右侧区域") {
      adjustFocus(horizontalDelta: 0.05, verticalDelta: 0)
    }
  }

  private var cropGrid: some View {
    ZStack {
      HStack(spacing: 0) {
        Spacer()
        Rectangle().fill(.white.opacity(0.34)).frame(width: 1)
        Spacer()
        Rectangle().fill(.white.opacity(0.34)).frame(width: 1)
        Spacer()
      }
      VStack(spacing: 0) {
        Spacer()
        Rectangle().fill(.white.opacity(0.34)).frame(height: 1)
        Spacer()
        Rectangle().fill(.white.opacity(0.34)).frame(height: 1)
        Spacer()
      }
    }
    .allowsHitTesting(false)
    .shadow(color: .black.opacity(0.24), radius: 1)
  }

  private func dragGesture(in containerSize: CGSize) -> some Gesture {
    DragGesture(minimumDistance: 1)
      .onChanged { value in
        guard let image else { return }
        let start = dragStartFocus ?? focus
        if dragStartFocus == nil { dragStartFocus = start }
        let layout = ThemeCropMath.cover(
          imageWidth: Double(image.size.width),
          imageHeight: Double(image.size.height),
          containerWidth: Double(containerSize.width),
          containerHeight: Double(containerSize.height),
          zoom: zoom
        )
        let translated = layout.translatedFocus(
          from: start,
          translationX: Double(value.translation.width),
          translationY: Double(value.translation.height)
        )
        if translated != focus { onFocusChanged(translated) }
      }
      .onEnded { _ in dragStartFocus = nil }
  }

  private func adjustFocus(horizontalDelta: Double, verticalDelta: Double) {
    let adjusted = ThemePreviewFocus(
      x: ThemeCropMath.clamp(focus.x + horizontalDelta),
      y: ThemeCropMath.clamp(focus.y + verticalDelta)
    )
    if adjusted != focus { onFocusChanged(adjusted) }
  }
}

private struct ThemeImportPreview: View {
  @Environment(\.colorScheme) private var colorScheme

  let artworks: [ThemeArtworkRole: ThemeArtworkPreview]
  let page: ThemePreviewPage
  let appearance: ThemeAppearance
  let safeArea: ThemeSafeArea
  let taskMode: ThemeTaskMode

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

  private var homeHero: ThemeArtworkPreview? { artworks[.homeHero] }
  private var homeBackground: ThemeArtworkPreview? { artworks[.homeBackground] }
  private var taskBackground: ThemeArtworkPreview? { artworks[.taskBackground] }

  private var resolvedSafeArea: ThemeSafeArea {
    safeArea.resolved(using: homeHero?.analysis?.safeArea)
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
    taskMode.previewStyle(
      forAspectRatio: taskBackground?.aspectRatio ?? ThemeArtworkRole.taskBackground.previewAspectRatio
    )
  }

  private var homeHeroDisplayFocus: ThemePreviewFocus? {
    homeHero?.focus
  }

  @ViewBuilder
  private func previewArtwork(_ role: ThemeArtworkRole) -> some View {
    if let artwork = artworks[role], let image = artwork.image {
      ThemePreviewArtwork(image: image, focus: artwork.focus, zoom: artwork.zoom)
    } else {
      ZStack {
        secondaryPanelBackground
        ProgressView()
          .controlSize(.small)
      }
    }
  }

  private var accessibilitySummary: String {
    let focus = page == .home ? homeHeroDisplayFocus : taskBackground?.focus
    let focusSummary = focus.map {
      "水平焦点 \(Int(($0.x * 100).rounded()))%，垂直焦点 \(Int(($0.y * 100).rounded()))%。"
    } ?? "图片载入中。"
    let zoomSummary: String
    switch page {
    case .home:
      zoomSummary = "首页顶部图缩放 \(zoomPercentage(homeHero?.zoom))%，首页背景图缩放 \(zoomPercentage(homeBackground?.zoom))%。"
    case .task:
      zoomSummary = "任务页背景图缩放 \(zoomPercentage(taskBackground?.zoom))%。"
    }
    switch page {
    case .home: return "首页效果预览。\(safeAreaSummary)\(zoomSummary)\(focusSummary)"
    case .task:
      let ratio = taskBackground?.aspectRatio ?? ThemeArtworkRole.taskBackground.previewAspectRatio
      return "任务页效果预览。\(taskMode.detail(forAspectRatio: ratio))\(zoomSummary)\(focusSummary)"
    }
  }

  private func zoomPercentage(_ zoom: Double?) -> Int {
    Int(((zoom ?? 1.0) * 100).rounded())
  }

  private var safeAreaSummary: String {
    if safeArea == .auto {
      guard homeHero?.analysis != nil else { return "正在分析首页文字位置。" }
      return "自动推荐为\(resolvedSafeArea.title)。"
    }
    return safeArea.detail
  }

  private var badgeText: String {
    switch page {
    case .home:
      if safeArea == .auto {
        return homeHero?.analysis == nil ? "分析中" : "自动 · \(resolvedSafeArea.title)"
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
            ZStack {
              previewArtwork(.homeBackground)
              (isLight ? Color.white : Color.black).opacity(isLight ? 0.66 : 0.60)
              VStack(spacing: 10) {
                ZStack {
                  if let image = homeHero?.image {
                    ThemePreviewArtwork(
                      image: image,
                      focus: homeHeroDisplayFocus ?? ThemePreviewFocus(x: 0.5, y: 0.5),
                      zoom: homeHero?.zoom ?? 1.0
                    )
                  } else {
                    previewArtwork(.homeHero)
                  }
                  homeScrim
                  homeContent
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(5.6, contentMode: .fit)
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
          previewArtwork(.taskBackground)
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
    .background(panelBackground.opacity(page == .task && taskStyle == .windowBackground ? 0.70 : 0.96))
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
        previewArtwork(.taskBackground)
        taskShade
      }
    case .topBanner:
      GeometryReader { geometry in
        ZStack(alignment: .top) {
          shellBackground
          ZStack {
            previewArtwork(.taskBackground)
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

private struct ThemeArtworkSlotRow: View {
  let draft: ThemeArtworkDraft
  let isSelected: Bool
  let onSelect: () -> Void
  let onReplace: () -> Void

  var body: some View {
    HStack(spacing: 8) {
      Button(action: onSelect) {
        HStack(spacing: 9) {
          ZStack {
            Color(nsColor: .underPageBackgroundColor)
            if let image = draft.previewAsset?.image {
              ThemePreviewArtwork(image: image, focus: draft.effectiveFocus, zoom: draft.zoom)
            } else {
              ProgressView().controlSize(.mini)
            }
          }
          .frame(width: 70, height: 44)
          .clipShape(RoundedRectangle(cornerRadius: 4))

          VStack(alignment: .leading, spacing: 3) {
            Label(draft.role.title, systemImage: draft.role.symbol)
              .font(.caption.weight(.semibold))
              .lineLimit(1)
            Text(draft.imageURL.lastPathComponent)
              .font(.caption2)
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
          Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("编辑\(draft.role.title)，当前图片 \(draft.imageURL.lastPathComponent)")
      .accessibilityValue(isSelected ? "已选中" : "未选中")

      Button(action: onReplace) {
        Label("更换", systemImage: "photo")
      }
      .buttonStyle(.bordered)
      .controlSize(.mini)
      .help("更换\(draft.role.title)")
      .accessibilityLabel("更换\(draft.role.title)图片")
    }
    .padding(8)
    .background(isSelected ? brandColor.opacity(0.10) : Color.clear)
    .overlay {
      RoundedRectangle(cornerRadius: 5)
        .stroke(isSelected ? brandColor.opacity(0.72) : Color(nsColor: .separatorColor))
    }
    .clipShape(RoundedRectangle(cornerRadius: 5))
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
  @State private var selectedRole: ThemeArtworkRole = .homeHero
  @State private var artworkDrafts: [ThemeArtworkRole: ThemeArtworkDraft]

  init(selection: ImportSelection) {
    self.selection = selection
    let suggested = selection.imageURL.deletingPathExtension().lastPathComponent
    _name = State(initialValue: suggested.isEmpty ? "我的主题" : suggested)
    _artworkDrafts = State(initialValue: Dictionary(uniqueKeysWithValues:
      ThemeArtworkRole.allCases.map { role in
        (role, ThemeArtworkDraft(role: role, imageURL: selection.imageURL))
      }
    ))
  }

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        VStack(alignment: .leading, spacing: 2) {
          Text("自定义主题")
            .font(.system(size: 19, weight: .semibold))
          Text("首张图片已用于三个位置，可分别更换并调整裁切")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        Spacer()
        Label("仅保存在本机", systemImage: "lock.fill")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      .padding(.horizontal, 20)
      .frame(height: 64)

      Divider()

      HStack(spacing: 0) {
        settingsColumn
          .frame(width: 318)
        Divider()
        previewColumn
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }

      Divider()
      footer
    }
    .frame(width: 1100, height: 760)
    .onChange(of: safeArea) { _ in previewPage = .home }
    .onChange(of: taskMode) { _ in previewPage = .task }
    .task(id: selection.imageURL.path) { await loadInitialPreview() }
    .interactiveDismissDisabled(model.isBusy)
    .overlay {
      if model.isBusy {
        BusyOverlay(title: model.operationTitle) { model.cancelCurrentOperation() }
      }
    }
  }

  private var settingsColumn: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 15) {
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

        Divider()
        FieldLabel("主题图片")
        ForEach(ThemeArtworkRole.allCases) { role in
          if let draft = artworkDrafts[role] {
            ThemeArtworkSlotRow(
              draft: draft,
              isSelected: selectedRole == role,
              onSelect: { select(role) },
              onReplace: { replaceImage(for: role) }
            )
          }
        }

        Divider()
        VStack(alignment: .leading, spacing: 6) {
          FieldLabel("首页文字位置")
          Picker("首页文字位置", selection: $safeArea) {
            ForEach(ThemeSafeArea.allCases) { option in Text(option.title).tag(option) }
          }
          .labelsHidden()
          SettingHelpText(text: safeAreaHelpText)
        }

        VStack(alignment: .leading, spacing: 6) {
          FieldLabel("任务页背景方式")
          Picker("任务页背景方式", selection: $taskMode) {
            ForEach(ThemeTaskMode.allCases) { option in Text(option.title).tag(option) }
          }
          .labelsHidden()
          SettingHelpText(text: taskMode.detail(forAspectRatio: taskImageAspectRatio))
        }
      }
      .padding(18)
    }
  }

  private var previewColumn: some View {
    VStack(alignment: .leading, spacing: 11) {
      HStack {
        Picker("预览页面", selection: $previewPage) {
          ForEach(ThemePreviewPage.allCases) { option in
            Label(option.title, systemImage: option.symbol).tag(option)
          }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(maxWidth: 360)
        Spacer()
        Label("实时预览", systemImage: "eye")
          .font(.caption)
          .foregroundStyle(.secondary)
      }

      ThemeImportPreview(
        artworks: previewArtworks,
        page: previewPage,
        appearance: appearance,
        safeArea: safeArea,
        taskMode: taskMode
      )
      .aspectRatio(16.0 / 9.0, contentMode: .fit)
      .frame(maxWidth: .infinity, maxHeight: 318)
      .animation(.easeInOut(duration: 0.16), value: previewPage)
      .animation(.easeInOut(duration: 0.16), value: safeArea)
      .animation(.easeInOut(duration: 0.16), value: taskMode)

      Divider()

      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 2) {
          Text(selectedRole.title)
            .font(.system(size: 14, weight: .semibold))
          Text(selectedRole.detail)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        Spacer()
        Toggle("自动焦点", isOn: automaticFocusBinding)
          .toggleStyle(.switch)
          .controlSize(.small)
        Button("居中") { centerSelectedArtwork() }
          .controlSize(.small)
      }

      ThemeCropEditor(
        image: selectedDraft?.previewAsset?.image,
        focus: selectedDraft?.effectiveFocus ?? ThemePreviewFocus(x: 0.5, y: 0.5),
        zoom: selectedDraft?.zoom ?? 1.0,
        accessibilityName: selectedRole.title,
        onFocusChanged: updateSelectedFocus
      )
      .aspectRatio(selectedRole.previewAspectRatio, contentMode: .fit)
      .frame(maxWidth: .infinity, maxHeight: 190)

      HStack(spacing: 8) {
        Label("拖动调整位置", systemImage: "hand.draw")
          .help(focusStatusText)
        Spacer()
        Text("缩放")
        Button { adjustSelectedZoom(by: -0.10) } label: {
          Image(systemName: "minus")
        }
        .buttonStyle(.borderless)
        .frame(width: 22, height: 22)
        .disabled((selectedDraft?.zoom ?? 1.0) <= 1.0)
        .help("缩小图片")
        .accessibilityLabel("缩小\(selectedRole.title)")

        Slider(value: zoomBinding, in: 1.0...3.0, step: 0.05)
          .frame(width: 150)
          .help("拖动滑杆调整\(selectedRole.title)缩放")
          .accessibilityLabel("\(selectedRole.title)缩放")
          .accessibilityValue(zoomStatusText)

        Button { adjustSelectedZoom(by: 0.10) } label: {
          Image(systemName: "plus")
        }
        .buttonStyle(.borderless)
        .frame(width: 22, height: 22)
        .disabled((selectedDraft?.zoom ?? 1.0) >= 3.0)
        .help("放大图片")
        .accessibilityLabel("放大\(selectedRole.title)")

        Text(zoomStatusText)
          .monospacedDigit()
          .frame(width: 46, alignment: .trailing)
      }
      .font(.caption)
      .foregroundStyle(.secondary)
    }
    .padding(18)
  }

  private var footer: some View {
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
      Spacer()
      Button {
        guard let artworks = importArtworks else { return }
        let options = ThemeImportOptions(
          name: name,
          appearance: appearance,
          safeArea: safeArea,
          taskMode: taskMode,
          artworks: artworks
        )
        Task { await model.importTheme(from: selection, options: options) }
      } label: {
        Label("导入并应用", systemImage: "checkmark")
      }
      .buttonStyle(.borderedProminent)
      .keyboardShortcut(.defaultAction)
      .disabled(!canImport || model.isBusy)
    }
    .padding(.horizontal, 16)
    .frame(height: 58)
  }

  private var selectedDraft: ThemeArtworkDraft? { artworkDrafts[selectedRole] }

  private var previewArtworks: [ThemeArtworkRole: ThemeArtworkPreview] {
    Dictionary(uniqueKeysWithValues: artworkDrafts.map { role, draft in
      (role, ThemeArtworkPreview(
        image: draft.previewAsset?.image,
        analysis: draft.previewAsset?.analysis,
        focus: draft.effectiveFocus,
        aspectRatio: draft.aspectRatio,
        zoom: draft.zoom
      ))
    })
  }

  private var taskImageAspectRatio: Double {
    artworkDrafts[.taskBackground]?.aspectRatio ?? ThemeArtworkRole.taskBackground.previewAspectRatio
  }

  private var importArtworks: ThemeImportArtworks? {
    guard let homeHero = artworkDrafts[.homeHero]?.importArtwork,
      let homeBackground = artworkDrafts[.homeBackground]?.importArtwork,
      let taskBackground = artworkDrafts[.taskBackground]?.importArtwork
    else { return nil }
    return ThemeImportArtworks(
      homeHero: homeHero,
      homeBackground: homeBackground,
      taskBackground: taskBackground
    )
  }

  private var canImport: Bool {
    !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && ThemeArtworkRole.allCases.allSatisfy { artworkDrafts[$0]?.previewAsset != nil }
  }

  private var automaticFocusBinding: Binding<Bool> {
    Binding(
      get: { selectedDraft?.automaticFocus ?? true },
      set: { setAutomaticFocus($0, for: selectedRole) }
    )
  }

  private var zoomBinding: Binding<Double> {
    Binding(
      get: { selectedDraft?.zoom ?? 1.0 },
      set: { setSelectedZoom($0) }
    )
  }

  private var zoomStatusText: String {
    "\(Int(((selectedDraft?.zoom ?? 1.0) * 100).rounded()))%"
  }

  private var focusStatusText: String {
    guard let draft = selectedDraft else { return "" }
    if draft.automaticFocus {
      return draft.previewAsset == nil ? "正在分析焦点" : "已自动识别焦点"
    }
    let focus = draft.effectiveFocus
    return "水平 \(Int((focus.x * 100).rounded()))% · 垂直 \(Int((focus.y * 100).rounded()))%"
  }

  private var resolvedSafeArea: ThemeSafeArea {
    safeArea.resolved(using: artworkDrafts[.homeHero]?.previewAsset?.analysis.safeArea)
  }

  private var safeAreaHelpText: String {
    guard safeArea == .auto else { return safeArea.detail }
    guard artworkDrafts[.homeHero]?.previewAsset != nil else {
      return "正在分析首页顶部图，完成后会显示预计的文字位置。"
    }
    let position: String
    switch resolvedSafeArea {
    case .left: position = "左侧"
    case .right: position = "右侧"
    default: position = "中间"
    }
    return "自动推荐：预计将首页文字放在\(position)。"
  }

  private func select(_ role: ThemeArtworkRole) {
    selectedRole = role
    previewPage = role == .taskBackground ? .task : .home
  }

  private func replaceImage(for role: ThemeArtworkRole) {
    guard let url = model.selectThemeImage(title: "选择\(role.title)") else { return }
    artworkDrafts[role] = ThemeArtworkDraft(role: role, imageURL: url)
    select(role)
    Task { await loadPreview(for: role, at: url) }
  }

  private func setAutomaticFocus(_ enabled: Bool, for role: ThemeArtworkRole) {
    guard var draft = artworkDrafts[role] else { return }
    if !enabled, draft.automaticFocus {
      let focus = draft.effectiveFocus
      draft.focusX = focus.x
      draft.focusY = focus.y
    }
    draft.automaticFocus = enabled
    artworkDrafts[role] = draft
  }

  private func centerSelectedArtwork() {
    guard var draft = selectedDraft else { return }
    draft.automaticFocus = false
    draft.focusX = 0.5
    draft.focusY = 0.5
    artworkDrafts[selectedRole] = draft
  }

  private func adjustSelectedZoom(by delta: Double) {
    setSelectedZoom((selectedDraft?.zoom ?? 1.0) + delta)
  }

  private func setSelectedZoom(_ zoom: Double) {
    guard var draft = selectedDraft else { return }
    draft.zoom = ThemeCropMath.clampZoom(zoom)
    artworkDrafts[selectedRole] = draft
  }

  private func updateSelectedFocus(_ focus: ThemePreviewFocus) {
    guard var draft = selectedDraft else { return }
    draft.automaticFocus = false
    draft.focusX = ThemeCropMath.clamp(focus.x)
    draft.focusY = ThemeCropMath.clamp(focus.y)
    artworkDrafts[selectedRole] = draft
  }

  private func loadInitialPreview() async {
    guard let asset = await loadThemeImagePreviewAsset(at: selection.imageURL) else { return }
    for role in ThemeArtworkRole.allCases {
      guard var draft = artworkDrafts[role], draft.imageURL == selection.imageURL,
        draft.previewAsset == nil
      else { continue }
      draft.previewAsset = asset
      artworkDrafts[role] = draft
    }
  }

  private func loadPreview(for role: ThemeArtworkRole, at url: URL) async {
    let asset = await loadThemeImagePreviewAsset(at: url)
    guard var draft = artworkDrafts[role], draft.imageURL == url else { return }
    draft.previewAsset = asset
    artworkDrafts[role] = draft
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

private struct UpdateBanner: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: "arrow.down.circle.fill")
        .font(.system(size: 20))
        .foregroundStyle(brandColor)
        .frame(width: 28)

      VStack(alignment: .leading, spacing: 2) {
        Text("Paletide v\(model.updateState.latestVersion ?? "新版") 可用")
          .font(.system(size: 13, weight: .semibold))
        Text("下载 DMG 后手动覆盖安装")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      Spacer(minLength: 12)
      Button("查看更新") {
        model.showUpdateDetails()
      }
      .buttonStyle(.borderedProminent)
      Button {
        model.dismissUpdateBanner()
      } label: {
        Image(systemName: "xmark")
          .frame(width: 18, height: 18)
      }
      .buttonStyle(.borderless)
      .help("关闭更新提示")
      .accessibilityLabel("关闭更新提示")
    }
    .padding(.horizontal, 16)
    .frame(minHeight: 58)
    .background(Color(nsColor: .controlBackgroundColor))
    .overlay(alignment: .bottom) { Divider() }
  }
}

private struct BusyOverlay: View {
  let title: String
  let onCancel: (() -> Void)?

  var body: some View {
    ZStack {
      Color.black.opacity(0.16)
        .ignoresSafeArea()
      HStack(spacing: 12) {
        ProgressView()
          .controlSize(.small)
        Text(title)
          .font(.system(size: 13, weight: .medium))
        if let onCancel {
          Divider()
            .frame(height: 18)
          Button("取消", action: onCancel)
            .buttonStyle(.borderless)
        }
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
    .disabled(!model.engine.canPause)
    Button {
      Task { await model.restoreOfficialAppearance() }
    } label: {
      Label("恢复官方外观", systemImage: "arrow.uturn.backward")
    }
    .disabled(!model.engine.canRestore)

    Divider()
    Button("退出主题助手") { NSApp.terminate(nil) }
  }
}
