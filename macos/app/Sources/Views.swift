import AppKit
import ImageIO
import SwiftUI

private let brandColor = Color(red: 0.84, green: 0.24, blue: 0.31)

struct EditorWindowConfigurator: NSViewRepresentable {
  let minimumSize: NSSize
  var preferredSize: NSSize? = nil
  var allowsClosing = true

  final class HostingView: NSView {
    var minimumSize: NSSize = .zero
    var preferredSize: NSSize?
    var allowsClosing = true
    weak var configuredWindow: NSWindow?
    var appliedInitialSize = false

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      configureWindow()
    }

    func configureWindow() {
      guard let window else { return }
      if configuredWindow !== window {
        configuredWindow = window
        appliedInitialSize = false
      }
      window.styleMask.insert(.resizable)
      window.contentMinSize = minimumSize
      window.contentMaxSize = NSSize(width: 10_000, height: 10_000)
      window.standardWindowButton(.closeButton)?.isEnabled = allowsClosing
      guard !appliedInitialSize, let preferredSize else { return }
      let visibleSize = window.screen?.visibleFrame.size ?? NSScreen.main?.visibleFrame.size
      let maximumSize = NSSize(
        width: max(minimumSize.width, (visibleSize?.width ?? preferredSize.width) - 24),
        height: max(minimumSize.height, (visibleSize?.height ?? preferredSize.height) - 24)
      )
      window.setContentSize(NSSize(
        width: min(preferredSize.width, maximumSize.width),
        height: min(preferredSize.height, maximumSize.height)
      ))
      appliedInitialSize = true
    }
  }

  func makeNSView(context: Context) -> HostingView {
    let view = HostingView(frame: .zero)
    view.minimumSize = minimumSize
    view.preferredSize = preferredSize
    view.allowsClosing = allowsClosing
    return view
  }

  func updateNSView(_ nsView: HostingView, context: Context) {
    nsView.minimumSize = minimumSize
    nsView.preferredSize = preferredSize
    nsView.allowsClosing = allowsClosing
    nsView.configureWindow()
  }
}

struct RootView: View {
  @EnvironmentObject private var model: AppModel
  @Environment(\.openWindow) private var openWindow
  @State private var showsCompositionTemplates = false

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
    .disabled(model.pendingCompositionEditor != nil)
    .tint(brandColor)
    .toolbar {
      ToolbarItemGroup(placement: .primaryAction) {
        if model.selectedSection == .themes {
          Menu {
            Button {
              model.chooseImage()
            } label: {
              Label("标准主题", systemImage: "photo.on.rectangle")
            }
            Button {
              showsCompositionTemplates = true
            } label: {
              Label("设计师模式", systemImage: "square.3.layers.3d")
            }
          } label: {
            Label("新建主题", systemImage: "plus")
          }
          .disabled(model.isBusy)
          .help("新建标准主题或设计师主题")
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
    .alert(item: rootNoticeBinding) { notice in
      makeUserNoticeAlert(for: notice, model: model)
    }
    .sheet(item: $model.pendingThemeEditor) { session in
      ThemeStudioSheet(session: session)
        .environmentObject(model)
    }
    .sheet(isPresented: $showsCompositionTemplates) {
      DesignerTemplatePickerSheet { template in
        showsCompositionTemplates = false
        model.createCompositionTheme(template: template)
      }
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
    .onAppear(perform: openDesignerWindowIfNeeded)
    .onChange(of: model.pendingCompositionEditor?.id) { sessionID in
      guard sessionID != nil else { return }
      openDesignerWindowIfNeeded()
    }
    .animation(.easeOut(duration: 0.18), value: model.toast)
  }

  private func openDesignerWindowIfNeeded() {
    guard model.pendingCompositionEditor != nil else { return }
    openWindow(id: PaletideWindowID.themeDesigner)
  }

  private var rootNoticeBinding: Binding<UserNotice?> {
    Binding(
      get: {
        guard model.pendingThemeEditor == nil,
          model.pendingCompositionEditor == nil
        else { return nil }
        return model.notice
      },
      set: { notice in
        guard model.pendingThemeEditor == nil,
          model.pendingCompositionEditor == nil
        else { return }
        model.notice = notice
      }
    )
  }
}

@MainActor
func makeUserNoticeAlert(for notice: UserNotice, model: AppModel) -> Alert {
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
            Text(theme.isBuiltIn ? "内置主题" : theme.kind == .composition ? "设计师主题" : "标准主题")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
          Spacer(minLength: 8)
          HStack(spacing: 8) {
            Button {
              theme.isBuiltIn ? model.duplicateTheme(theme) : model.editTheme(theme)
            } label: {
              Image(systemName: theme.isBuiltIn ? "doc.badge.plus" : "pencil")
            }
            .buttonStyle(.borderless)
            .help(theme.isBuiltIn ? "基于此主题创建" : "编辑主题")
            .accessibilityLabel(theme.isBuiltIn ? "基于此主题创建" : "编辑主题")

            if theme.kind == .standard {
              Button {
                model.createCompositionCopy(theme)
              } label: {
                Image(systemName: "square.3.layers.3d")
              }
              .buttonStyle(.borderless)
              .help("创建设计师副本")
              .accessibilityLabel("创建设计师副本")
            }

            if !theme.isBuiltIn {
              Button {
                model.duplicateTheme(theme)
              } label: {
                Image(systemName: "doc.on.doc")
              }
              .buttonStyle(.borderless)
              .help("复制主题")
              .accessibilityLabel("复制主题")

              Button(role: .destructive) {
                model.deleteTheme(theme)
              } label: {
                Image(systemName: "trash")
              }
              .buttonStyle(.borderless)
              .help("删除主题")
            }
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
        Label("新建标准主题", systemImage: "photo.on.rectangle")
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
          Text("官方网站")
            .font(.headline)
          HStack(alignment: .center, spacing: 12) {
            Image(systemName: "globe")
              .foregroundStyle(brandColor)
              .frame(width: 22)
            VStack(alignment: .leading, spacing: 3) {
              Text("paletide.haoyunqiankun.com")
                .font(.system(size: 14, weight: .semibold))
              Text("产品介绍、最新版本与使用信息")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button {
              model.openOfficialWebsite()
            } label: {
              Label("访问官网", systemImage: "arrow.up.right.square")
            }
            .buttonStyle(.bordered)
          }
          .padding(.horizontal, 14)
          .padding(.vertical, 12)
          .background(Color(nsColor: .controlBackgroundColor))
          .clipShape(RoundedRectangle(cornerRadius: 6))
          .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)) }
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

private struct ThemeArtworkPreview {
  let image: NSImage?
  let analysis: ThemeImagePreviewAnalysis?
  let focus: ThemePreviewFocus
  let aspectRatio: Double
  let zoom: Double
  let effects: ThemeArtworkEffects?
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
  var palette: ThemePalette = .automatic(for: .auto)
  var effects: ThemeEffects?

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

  private var previewColors: ThemeColors {
    palette.mode == .custom
      ? palette.colors.normalized
      : ThemeAdaptivePalette.colors(
        sample: homeBackground?.analysis?.accentRGB,
        appearance: isLight ? .light : .dark
      )
  }

  private var shellBackground: Color { Color(themeHex: previewColors.background) }
  private var panelBackground: Color { Color(themeHex: previewColors.panel) }
  private var secondaryPanelBackground: Color { Color(themeHex: previewColors.panelAlt) }
  private var foreground: Color { Color(themeHex: previewColors.text) }
  private var accent: Color { Color(themeHex: previewColors.accent) }
  private var surface: ThemeSurfaceEffects { effects?.surface ?? ThemeEffects.legacy.surface }
  private var surfaceCornerRadius: CGFloat { CGFloat(surface.cornerRadius * 0.42) }
  private var glowIntensity: Double {
    guard effects?.glow.mode != .off else { return 0 }
    return effects?.glow.intensity ?? 0
  }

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
      let treatment = artwork.effects ?? effects?.artwork ?? .legacy
      ZStack {
        ThemePreviewArtwork(image: image, focus: artwork.focus, zoom: artwork.zoom)
          .opacity(treatment.opacity)
          .brightness(treatment.brightness - 1)
          .saturation(treatment.saturation)
          .blur(radius: treatment.blur * 0.35)
        (isLight ? Color.white : Color.black).opacity(treatment.scrim)
      }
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
                  previewArtwork(.homeHero)
                  homeScrim
                  homeContent
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(5.6, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: surfaceCornerRadius))
                .shadow(
                  color: accent.opacity(glowIntensity * 0.55),
                  radius: glowIntensity * 16
                )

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
                    .background { previewSurface(opacity: 0.78) }
                    .clipShape(RoundedRectangle(cornerRadius: surfaceCornerRadius))
                    .overlay {
                      RoundedRectangle(cornerRadius: surfaceCornerRadius)
                        .stroke(accent.opacity(surface.border * 0.34), lineWidth: max(0.5, surface.border))
                    }
                    .shadow(
                      color: .black.opacity(surface.shadow * 0.18),
                      radius: surface.shadow * 7,
                      y: surface.shadow * 2
                    )
                  }
                }
                Spacer(minLength: 0)
              }
              .padding(11)
            }
          }
        }
        previewBadge
        if effects?.motion.mode == .dynamic, (effects?.motion.intensity ?? 0) > 0 {
          ThemeStudioSparkles(color: accent, intensity: effects?.motion.intensity ?? 0.5)
        }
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
    .background { previewSurface(opacity: translucent ? 0.72 : 1) }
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
    .background {
      previewSurface(opacity: page == .task && taskStyle == .windowBackground ? 0.70 : 0.96)
    }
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
          .fill(panelBackground.opacity(0.88 * surface.opacity))
          .frame(width: 126, height: 28)
        Spacer()
      }
      HStack {
        Spacer()
        RoundedRectangle(cornerRadius: 5)
          .fill(secondaryPanelBackground.opacity(0.90 * surface.opacity))
          .frame(width: 104, height: 24)
      }
      HStack {
        RoundedRectangle(cornerRadius: 5)
          .fill(panelBackground.opacity(0.88 * surface.opacity))
          .frame(width: 148, height: 36)
        Spacer()
      }
      Spacer(minLength: 0)
      RoundedRectangle(cornerRadius: 7)
        .fill(panelBackground.opacity(0.94 * surface.opacity))
        .overlay {
          RoundedRectangle(cornerRadius: 7)
            .stroke(accent.opacity(0.16 + surface.border * 0.28), lineWidth: max(0.5, surface.border))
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

  @ViewBuilder
  private func previewSurface(opacity: Double) -> some View {
    ZStack {
      panelBackground.opacity(opacity * surface.opacity)
      if surface.material != .solid {
        Rectangle()
          .fill(surface.material == .crystal ? .ultraThinMaterial : .thinMaterial)
          .opacity(min(0.82, surface.blur / 30))
      }
    }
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

private struct LegacyThemeArtworkDraft {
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

private struct ThemeArtworkSlotRow: View {
  let draft: LegacyThemeArtworkDraft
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

private enum ThemeStudioLevel: String, CaseIterable, Identifiable {
  case basic
  case advanced

  var id: String { rawValue }
  var title: String { self == .basic ? "常用" : "精细参数" }
}

private struct ThemeStudioLoadedAsset {
  let url: URL
  let asset: ThemeImagePreviewAsset
}

private struct ThemeStudioSheet: View {
  @EnvironmentObject private var model: AppModel
  @Environment(\.dismiss) private var dismiss

  let session: ThemeEditorSession
  private let baselineDraft: ThemeEditorDraft

  @State private var draft: ThemeEditorDraft
  @State private var level: ThemeStudioLevel = .basic
  @State private var previewPage: ThemePreviewPage = .home
  @State private var previewAppearance: ThemeAppearance
  @State private var selectedRole: ThemeArtworkRole = .homeHero
  @State private var loadedAssets: [ThemeArtworkRole: ThemeStudioLoadedAsset] = [:]
  @State private var undoStack: [ThemeEditorDraft] = []
  @State private var redoStack: [ThemeEditorDraft] = []
  @State private var selectedEffectsPreset: ThemeEffectsPreset?

  init(session: ThemeEditorSession) {
    self.session = session
    baselineDraft = session.draft
    _draft = State(initialValue: session.draft)
    _previewAppearance = State(initialValue: session.draft.appearance == .dark ? .dark : .light)
    let preset = ThemeEffectsPreset.allCases.first { $0.effects == session.draft.effects }
    _selectedEffectsPreset = State(initialValue: preset)
  }

  var body: some View {
    VStack(spacing: 0) {
      header
      Divider()
      HStack(spacing: 0) {
        settingsColumn
          .frame(width: 370)
        Divider()
        previewColumn
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
      Divider()
      footer
    }
    .frame(minWidth: 940, idealWidth: 1_140, minHeight: 620, idealHeight: 740)
    .background(EditorWindowConfigurator(
      minimumSize: NSSize(width: 940, height: 620),
      preferredSize: NSSize(width: 1_140, height: 740)
    ))
    .task(id: previewLoadKey) { await loadCurrentPreviews() }
    .interactiveDismissDisabled(model.isBusy)
    .alert(item: $model.notice) { makeUserNoticeAlert(for: $0, model: model) }
    .overlay {
      if model.isBusy {
        BusyOverlay(title: model.operationTitle) { model.cancelCurrentOperation() }
      }
    }
  }

  private var header: some View {
    HStack(spacing: 14) {
      VStack(alignment: .leading, spacing: 2) {
        Text(session.origin.title)
          .font(.system(size: 19, weight: .semibold))
        Text("主题工作室")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      Spacer()
      Picker("编辑模式", selection: $level) {
        ForEach(ThemeStudioLevel.allCases) { Text($0.title).tag($0) }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .frame(width: 160)

      Button(action: undo) { Image(systemName: "arrow.uturn.backward") }
        .disabled(undoStack.isEmpty || model.isBusy)
        .help("撤销")
      Button(action: redo) { Image(systemName: "arrow.uturn.forward") }
        .disabled(redoStack.isEmpty || model.isBusy)
        .help("重做")
      Button(action: restoreBaseline) { Image(systemName: "arrow.counterclockwise") }
        .disabled(draft == baselineDraft || model.isBusy)
        .help("恢复预设")
      Label("仅保存在本机", systemImage: "lock.fill")
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    .padding(.horizontal, 20)
    .frame(height: 66)
  }

  private var settingsColumn: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        GroupBox {
          VStack(alignment: .leading, spacing: 10) {
            FieldLabel("主题名称")
            TextField("主题名称", text: draftBinding(\.name))
              .textFieldStyle(.roundedBorder)
            FieldLabel("外观")
            Picker("外观", selection: draftBinding(\.appearance)) {
              ForEach(ThemeAppearance.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
          }
          .padding(.top, 4)
        } label: {
          Label("主题", systemImage: "paintpalette")
        }

        artworkSettings
        paletteSettings
        surfaceSettings
        motionSettings
      }
      .padding(16)
    }
  }

  private var artworkSettings: some View {
    GroupBox {
      VStack(alignment: .leading, spacing: 10) {
        ForEach(ThemeArtworkRole.allCases) { role in
          let artwork = draft.artworks.artwork(for: role)
          ThemeStudioArtworkRow(
            artwork: artwork,
            asset: previewAsset(for: role),
            focus: effectiveFocus(for: role),
            isSelected: selectedRole == role,
            onSelect: { select(role) },
            onReplace: { replaceImage(for: role) }
          )
        }

        FieldLabel("首页文字位置")
        Picker("首页文字位置", selection: draftBinding(\.safeArea)) {
          ForEach(ThemeSafeArea.allCases) { Text($0.title).tag($0) }
        }
        .labelsHidden()

        FieldLabel("任务页背景方式")
        Picker("任务页背景方式", selection: draftBinding(\.taskMode)) {
          ForEach(ThemeTaskMode.allCases) { Text($0.title).tag($0) }
        }
        .labelsHidden()

        if level == .advanced {
          Divider()
          Toggle("单独调整\(selectedRole.title)", isOn: artworkOverrideBinding)
          if selectedArtwork.effects != nil {
            StudioSlider(title: "透明度", value: artworkEffectBinding(\.opacity), range: 0...1, step: 0.05, format: .percent)
            StudioSlider(title: "亮度", value: artworkEffectBinding(\.brightness), range: 0.5...1.5, step: 0.05, format: .percent)
            StudioSlider(title: "饱和度", value: artworkEffectBinding(\.saturation), range: 0...2, step: 0.05, format: .percent)
            StudioSlider(title: "柔焦", value: artworkEffectBinding(\.blur), range: 0...16, step: 1, format: .points)
            StudioSlider(title: "遮罩", value: artworkEffectBinding(\.scrim), range: 0...0.85, step: 0.05, format: .percent)
          }
        }
      }
      .padding(.top, 4)
    } label: {
      Label("画面", systemImage: "photo.on.rectangle.angled")
    }
  }

  private var paletteSettings: some View {
    GroupBox {
      VStack(alignment: .leading, spacing: 10) {
        Picker("配色方式", selection: paletteModeBinding) {
          ForEach(ThemePaletteMode.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()

        if draft.palette.mode == .automatic {
          SettingHelpText(text: "应用时从图片提取配色；不会上传图片。")
        } else {
          HStack(spacing: 8) {
            ForEach(ThemePalettePreset.allCases) { preset in
              Button {
                applyPalettePreset(preset)
              } label: {
                VStack(spacing: 4) {
                  Circle()
                    .fill(Color(themeHex: preset.colors(for: draft.appearance).accent))
                    .frame(width: 22, height: 22)
                  Text(preset.title).font(.caption2)
                }
              }
              .buttonStyle(.plain)
              .help("使用\(preset.title)色板")
            }
          }

          ThemeColorControl(title: "主色", value: colorBinding(\.accent))
          ThemeColorControl(title: "辅助色", value: colorBinding(\.secondary))
          ThemeColorControl(title: "点缀色", value: colorBinding(\.highlight))

          if level == .advanced {
            ThemeColorControl(title: "背景", value: colorBinding(\.background))
            ThemeColorControl(title: "面板", value: colorBinding(\.panel))
            ThemeColorControl(title: "次级面板", value: colorBinding(\.panelAlt))
            ThemeColorControl(title: "主色高光", value: colorBinding(\.accentAlt))
            ThemeColorControl(title: "文字", value: colorBinding(\.text))
            ThemeColorControl(title: "次要文字", value: colorBinding(\.muted))
            ThemeColorControl(title: "边线", value: colorBinding(\.line))
          }

          if !contrastAssessment.passes {
            HStack(spacing: 8) {
              Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
              Text("文字对比度仅 \(contrastAssessment.minimumRatio, specifier: "%.1f"):1")
                .font(.caption)
              Spacer()
              Button("一键修复", action: repairContrast)
                .controlSize(.small)
            }
          }
        }
      }
      .padding(.top, 4)
    } label: {
      Label("配色", systemImage: "eyedropper.halffull")
    }
  }

  private var surfaceSettings: some View {
    GroupBox {
      VStack(alignment: .leading, spacing: 10) {
        Picker("效果预设", selection: effectsPresetBinding) {
          ForEach(ThemeEffectsPreset.allCases) { Text($0.title).tag(Optional($0)) }
          Text("自定义").tag(Optional<ThemeEffectsPreset>.none)
        }
        .pickerStyle(.segmented)
        .labelsHidden()

        if level == .advanced {
          Picker("材质", selection: effectBinding(\.surface.material)) {
            ForEach(ThemeSurfaceMaterial.allCases) { Text($0.title).tag($0) }
          }
          .pickerStyle(.segmented)
          StudioSlider(title: "面板透明", value: effectBinding(\.surface.opacity), range: 0.35...1, step: 0.05, format: .percent)
          StudioSlider(title: "玻璃模糊", value: effectBinding(\.surface.blur), range: 0...30, step: 1, format: .points)
          StudioSlider(title: "边框", value: effectBinding(\.surface.border), range: 0...1, step: 0.05, format: .percent)
          StudioSlider(title: "圆角", value: effectBinding(\.surface.cornerRadius), range: 8...20, step: 1, format: .points)
          StudioSlider(title: "阴影", value: effectBinding(\.surface.shadow), range: 0...1, step: 0.05, format: .percent)
        } else {
          SettingHelpText(text: selectedEffectsPreset == .classic ? "保持当前 Paletide 视觉。" : "预设会统一调整面板、光效和画面质感。")
        }
      }
      .padding(.top, 4)
    } label: {
      Label("质感", systemImage: "square.3.layers.3d")
    }
  }

  private var motionSettings: some View {
    GroupBox {
      VStack(alignment: .leading, spacing: 10) {
        FieldLabel("动效")
        Picker("动效", selection: effectBinding(\.motion.mode)) {
          ForEach(ThemeMotionMode.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        if activeEffects.motion.mode != .off {
          StudioSlider(title: "动效强度", value: effectBinding(\.motion.intensity), range: 0...1, step: 0.05, format: .percent)
        }

        FieldLabel("光效")
        Picker("光效", selection: effectBinding(\.glow.mode)) {
          ForEach(ThemeGlowMode.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        if level == .advanced && activeEffects.glow.mode != .off {
          StudioSlider(title: "光效强度", value: effectBinding(\.glow.intensity), range: 0...1, step: 0.05, format: .percent)
        }
      }
      .padding(.top, 4)
    } label: {
      Label("动效", systemImage: "sparkles")
    }
  }

  private var previewColumn: some View {
    VStack(alignment: .leading, spacing: 11) {
      HStack(spacing: 12) {
        Picker("预览页面", selection: $previewPage) {
          ForEach(ThemePreviewPage.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(width: 320)

        Picker("预览外观", selection: $previewAppearance) {
          Text("浅色").tag(ThemeAppearance.light)
          Text("深色").tag(ThemeAppearance.dark)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(width: 150)
        Spacer()
        Label("实时预览", systemImage: "eye")
          .font(.caption)
          .foregroundStyle(.secondary)
      }

      ThemeImportPreview(
        artworks: previewArtworks,
        page: previewPage,
        appearance: previewAppearance,
        safeArea: draft.safeArea,
        taskMode: draft.taskMode,
        palette: draft.palette,
        effects: draft.effects
      )
      .aspectRatio(16.0 / 9.0, contentMode: .fit)
      .frame(maxWidth: .infinity, maxHeight: 270)
      .animation(.easeInOut(duration: 0.16), value: previewPage)

      Divider()

      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 2) {
          Text(selectedRole.title).font(.system(size: 14, weight: .semibold))
          Text(selectedRole.detail).font(.caption).foregroundStyle(.secondary)
        }
        Spacer()
        Toggle("自动焦点", isOn: automaticFocusBinding)
          .toggleStyle(.switch)
          .controlSize(.small)
        Button("居中", action: centerSelectedArtwork)
          .controlSize(.small)
      }

      ThemeCropEditor(
        image: previewAsset(for: selectedRole)?.image,
        focus: effectiveFocus(for: selectedRole),
        zoom: selectedArtwork.zoom,
        accessibilityName: selectedRole.title,
        onFocusChanged: updateSelectedFocus
      )
      .aspectRatio(selectedRole.previewAspectRatio, contentMode: .fit)
      .frame(maxWidth: .infinity, maxHeight: 130)

      HStack(spacing: 8) {
        Label("拖动调整位置", systemImage: "hand.draw")
        Spacer()
        Text("缩放")
        Button { adjustSelectedZoom(by: -0.1) } label: { Image(systemName: "minus") }
          .buttonStyle(.borderless)
          .disabled(selectedArtwork.zoom <= 1)
        Slider(value: zoomBinding, in: 1...3, step: 0.05)
          .frame(width: 180)
        Button { adjustSelectedZoom(by: 0.1) } label: { Image(systemName: "plus") }
          .buttonStyle(.borderless)
          .disabled(selectedArtwork.zoom >= 3)
        Text("\(Int((selectedArtwork.zoom * 100).rounded()))%")
          .monospacedDigit()
          .frame(width: 46, alignment: .trailing)
      }
      .font(.caption)
      .foregroundStyle(.secondary)
      Spacer(minLength: 0)
    }
    .padding(18)
  }

  private var footer: some View {
    HStack {
      Button("取消") {
        model.cancelThemeEditor()
        dismiss()
      }
      .keyboardShortcut(.cancelAction)
      .disabled(model.isBusy)
      Label("请仅使用你有权使用的图片", systemImage: "checkmark.shield")
        .font(.caption)
        .foregroundStyle(.secondary)
      Spacer()
      Button("仅保存") { save(apply: false) }
        .disabled(!canSave || model.isBusy)
      Button {
        save(apply: true)
      } label: {
        Label("保存并应用", systemImage: "checkmark")
      }
      .buttonStyle(.borderedProminent)
      .keyboardShortcut(.defaultAction)
      .disabled(!canSave || model.isBusy)
    }
    .padding(.horizontal, 16)
    .frame(height: 58)
  }

  private var previewLoadKey: String {
    ThemeArtworkRole.allCases.map { draft.artworks.artwork(for: $0).imageURL.path }.joined(separator: "|")
  }

  private var selectedArtwork: ThemeArtworkDraft { draft.artworks.artwork(for: selectedRole) }
  private var activeEffects: ThemeEffects { draft.effects ?? .legacy }
  private var contrastAssessment: ThemeContrastAssessment {
    ThemeContrastAssessment(colors: draft.palette.colors)
  }
  private var canSave: Bool {
    !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && draft.artworks.all.allSatisfy { FileManager.default.isReadableFile(atPath: $0.imageURL.path) }
      && ThemeArtworkRole.allCases.allSatisfy {
        !draft.artworks.artwork(for: $0).automaticFocus || previewAsset(for: $0) != nil
      }
  }

  private var previewArtworks: [ThemeArtworkRole: ThemeArtworkPreview] {
    Dictionary(uniqueKeysWithValues: ThemeArtworkRole.allCases.map { role in
      let artwork = draft.artworks.artwork(for: role)
      let asset = previewAsset(for: role)
      let ratio: Double
      if let size = asset?.image.size, size.width > 0, size.height > 0 {
        ratio = Double(size.width / size.height)
      } else {
        ratio = role.previewAspectRatio
      }
      return (role, ThemeArtworkPreview(
        image: asset?.image,
        analysis: asset?.analysis,
        focus: effectiveFocus(for: role),
        aspectRatio: ratio,
        zoom: artwork.zoom,
        effects: artwork.effects
      ))
    })
  }

  private var automaticFocusBinding: Binding<Bool> {
    Binding(
      get: { selectedArtwork.automaticFocus },
      set: { enabled in
        updateDraft { next in
          var artwork = next.artworks.artwork(for: selectedRole)
          if !enabled && artwork.automaticFocus {
            let focus = effectiveFocus(for: selectedRole)
            artwork.focusX = focus.x
            artwork.focusY = focus.y
          }
          artwork.automaticFocus = enabled
          next.artworks.set(artwork, for: selectedRole)
        }
      }
    )
  }

  private var zoomBinding: Binding<Double> {
    Binding(get: { selectedArtwork.zoom }, set: { setSelectedZoom($0) })
  }

  private var paletteModeBinding: Binding<ThemePaletteMode> {
    Binding(
      get: { draft.palette.mode },
      set: { mode in
        updateDraft { next in
          if mode == .custom, next.palette.mode == .automatic {
            next.palette.colors = ThemeAdaptivePalette.colors(
              sample: previewAsset(for: .homeBackground)?.analysis.accentRGB,
              appearance: previewAppearance
            )
          }
          next.palette.mode = mode
          next.palette.persistenceMode = mode == .automatic ? .auto : .custom
        }
      }
    )
  }

  private var effectsPresetBinding: Binding<ThemeEffectsPreset?> {
    Binding(
      get: { selectedEffectsPreset },
      set: { preset in
        selectedEffectsPreset = preset
        guard let preset else { return }
        updateDraft { next in
          next.effects = preset.effects
          next.effectsMode = preset == .classic ? .classic : .custom
          if preset == .classic {
            for role in ThemeArtworkRole.allCases {
              var artwork = next.artworks.artwork(for: role)
              artwork.effects = nil
              next.artworks.set(artwork, for: role)
            }
          }
        }
      }
    )
  }

  private var artworkOverrideBinding: Binding<Bool> {
    Binding(
      get: { selectedArtwork.effects != nil },
      set: { enabled in
        selectedEffectsPreset = nil
        updateDraft { next in
          next.effectsMode = .custom
          next.effects = next.effects ?? .legacy
          var artwork = next.artworks.artwork(for: selectedRole)
          artwork.effects = enabled ? activeEffects.artwork : nil
          next.artworks.set(artwork, for: selectedRole)
        }
      }
    )
  }

  private func draftBinding<Value>(_ keyPath: WritableKeyPath<ThemeEditorDraft, Value>) -> Binding<Value> {
    Binding(
      get: { draft[keyPath: keyPath] },
      set: { value in updateDraft { $0[keyPath: keyPath] = value } }
    )
  }

  private func colorBinding(_ keyPath: WritableKeyPath<ThemeColors, String>) -> Binding<String> {
    Binding(
      get: { draft.palette.colors[keyPath: keyPath] },
      set: { value in
        updateDraft {
          $0.palette.mode = .custom
          $0.palette.persistenceMode = .custom
          $0.palette.colors[keyPath: keyPath] = ThemeColorCodec.hex(value) ?? value
        }
      }
    )
  }

  private func effectBinding<Value>(_ keyPath: WritableKeyPath<ThemeEffects, Value>) -> Binding<Value> {
    Binding(
      get: { activeEffects[keyPath: keyPath] },
      set: { value in
        selectedEffectsPreset = nil
        updateDraft {
          var effects = $0.effects ?? .legacy
          effects[keyPath: keyPath] = value
          $0.effects = effects.normalized
          $0.effectsMode = .custom
        }
      }
    )
  }

  private func artworkEffectBinding(
    _ keyPath: WritableKeyPath<ThemeArtworkEffects, Double>
  ) -> Binding<Double> {
    Binding(
      get: { (selectedArtwork.effects ?? activeEffects.artwork)[keyPath: keyPath] },
      set: { value in
        selectedEffectsPreset = nil
        updateDraft { next in
          next.effectsMode = .custom
          next.effects = next.effects ?? .legacy
          var artwork = next.artworks.artwork(for: selectedRole)
          var effects = artwork.effects ?? activeEffects.artwork
          effects[keyPath: keyPath] = value
          artwork.effects = effects.normalized
          next.artworks.set(artwork, for: selectedRole)
        }
      }
    )
  }

  private func updateDraft(_ mutation: (inout ThemeEditorDraft) -> Void) {
    var next = draft
    mutation(&next)
    guard next != draft else { return }
    undoStack.append(draft)
    if undoStack.count > 50 { undoStack.removeFirst(undoStack.count - 50) }
    redoStack.removeAll()
    draft = next
  }

  private func undo() {
    guard let previous = undoStack.popLast() else { return }
    redoStack.append(draft)
    draft = previous
    syncEffectsPreset()
  }

  private func redo() {
    guard let next = redoStack.popLast() else { return }
    undoStack.append(draft)
    draft = next
    syncEffectsPreset()
  }

  private func restoreBaseline() {
    guard draft != baselineDraft else { return }
    undoStack.append(draft)
    redoStack.removeAll()
    draft = baselineDraft
    syncEffectsPreset()
  }

  private func select(_ role: ThemeArtworkRole) {
    selectedRole = role
    previewPage = role == .taskBackground ? .task : .home
  }

  private func replaceImage(for role: ThemeArtworkRole) {
    guard let url = model.selectThemeImage(
      title: "选择\(role.title)",
      purpose: "标准主题「\(role.title)」"
    ) else { return }
    updateDraft { next in
      let existing = next.artworks.artwork(for: role)
      next.artworks.set(
        ThemeArtworkDraft(role: role, imageURL: url, effects: existing.effects),
        for: role
      )
    }
    select(role)
  }

  private func effectiveFocus(for role: ThemeArtworkRole) -> ThemePreviewFocus {
    let artwork = draft.artworks.artwork(for: role)
    let asset = previewAsset(for: role)
    return artwork.effectiveFocus(analyzedFocus: asset.map {
      ThemePreviewFocus(x: $0.analysis.focusX, y: $0.analysis.focusY)
    })
  }

  private func previewAsset(for role: ThemeArtworkRole) -> ThemeImagePreviewAsset? {
    let loaded = loadedAssets[role]
    return loaded?.url == draft.artworks.artwork(for: role).imageURL ? loaded?.asset : nil
  }

  private func centerSelectedArtwork() {
    updateDraft { next in
      var artwork = next.artworks.artwork(for: selectedRole)
      artwork.automaticFocus = false
      artwork.focusX = 0.5
      artwork.focusY = 0.5
      next.artworks.set(artwork, for: selectedRole)
    }
  }

  private func updateSelectedFocus(_ focus: ThemePreviewFocus) {
    updateDraft { next in
      var artwork = next.artworks.artwork(for: selectedRole)
      artwork.automaticFocus = false
      artwork.focusX = ThemeCropMath.clamp(focus.x)
      artwork.focusY = ThemeCropMath.clamp(focus.y)
      next.artworks.set(artwork, for: selectedRole)
    }
  }

  private func adjustSelectedZoom(by delta: Double) { setSelectedZoom(selectedArtwork.zoom + delta) }

  private func setSelectedZoom(_ zoom: Double) {
    updateDraft { next in
      var artwork = next.artworks.artwork(for: selectedRole)
      artwork.zoom = ThemeArtworkZoom.clamp(zoom)
      next.artworks.set(artwork, for: selectedRole)
    }
  }

  private func applyPalettePreset(_ preset: ThemePalettePreset) {
    updateDraft {
      $0.palette.mode = .custom
      $0.palette.persistenceMode = .custom
      $0.palette.colors = preset.colors(for: $0.appearance)
    }
  }

  private func repairContrast() {
    updateDraft { next in
      let text = ThemeColorCodec.accessibleTextColor(
        for: [next.palette.colors.background, next.palette.colors.panel]
      )
      next.palette.colors.text = text
      next.palette.colors.muted = text
      next.palette.persistenceMode = .custom
    }
  }

  private func syncEffectsPreset() {
    if draft.effectsMode == .classic {
      selectedEffectsPreset = .classic
    } else {
      selectedEffectsPreset = ThemeEffectsPreset.allCases.first { $0.effects == draft.effects }
    }
  }

  private func save(apply: Bool) {
    let analyzed = Dictionary(uniqueKeysWithValues: ThemeArtworkRole.allCases.compactMap { role in
      previewAsset(for: role).map {
        (role, ThemePreviewFocus(x: $0.analysis.focusX, y: $0.analysis.focusY))
      }
    })
    let resolved = draft.resolvingAutomaticFocus(analyzed)
    Task { await model.saveThemeEditor(draft: resolved, origin: session.origin, apply: apply) }
  }

  private func loadCurrentPreviews() async {
    for role in ThemeArtworkRole.allCases {
      let url = draft.artworks.artwork(for: role).imageURL
      if loadedAssets[role]?.url == url { continue }
      guard let asset = await loadThemeImagePreviewAsset(at: url),
        draft.artworks.artwork(for: role).imageURL == url
      else { continue }
      loadedAssets[role] = ThemeStudioLoadedAsset(url: url, asset: asset)
    }
  }
}

private struct ThemeStudioArtworkRow: View {
  let artwork: ThemeArtworkDraft
  let asset: ThemeImagePreviewAsset?
  let focus: ThemePreviewFocus
  let isSelected: Bool
  let onSelect: () -> Void
  let onReplace: () -> Void

  var body: some View {
    HStack(spacing: 8) {
      Button(action: onSelect) {
        HStack(spacing: 9) {
          ZStack {
            Color(nsColor: .underPageBackgroundColor)
            if let image = asset?.image {
              ThemePreviewArtwork(image: image, focus: focus, zoom: artwork.zoom)
            } else {
              ProgressView().controlSize(.mini)
            }
          }
          .frame(width: 70, height: 44)
          .clipShape(RoundedRectangle(cornerRadius: 4))
          VStack(alignment: .leading, spacing: 3) {
            Label(artwork.role.title, systemImage: artwork.role.symbol)
              .font(.caption.weight(.semibold))
              .lineLimit(1)
            Text(artwork.imageURL.lastPathComponent)
              .font(.caption2)
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
          Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      Button(action: onReplace) { Image(systemName: "photo") }
        .buttonStyle(.borderless)
        .help("更换\(artwork.role.title)")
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

private enum StudioSliderFormat {
  case percent
  case points
}

private struct StudioSlider: View {
  let title: String
  @Binding var value: Double
  let range: ClosedRange<Double>
  let step: Double
  let format: StudioSliderFormat

  var body: some View {
    HStack(spacing: 8) {
      Text(title).frame(width: 66, alignment: .leading)
      Slider(value: $value, in: range, step: step)
      Text(displayValue)
        .monospacedDigit()
        .frame(width: 48, alignment: .trailing)
    }
    .font(.caption)
  }

  private var displayValue: String {
    switch format {
    case .percent: return "\(Int((value * 100).rounded()))%"
    case .points: return "\(Int(value.rounded()))"
    }
  }
}

private struct ThemeColorControl: View {
  let title: String
  @Binding var value: String

  var body: some View {
    HStack {
      Text(title).font(.caption)
      Spacer()
      Text(value)
        .font(.caption.monospaced())
        .foregroundStyle(.secondary)
      ColorPicker("选择\(title)", selection: colorBinding, supportsOpacity: false)
        .labelsHidden()
        .frame(width: 28)
    }
  }

  private var colorBinding: Binding<Color> {
    Binding(
      get: { Color(themeHex: value) },
      set: { value = $0.themeHexString }
    )
  }
}

private struct ThemeStudioSparkles: View {
  let color: Color
  let intensity: Double

  var body: some View {
    GeometryReader { geometry in
      ForEach(0..<8, id: \.self) { index in
        Circle()
          .fill(color.opacity(intensity * 0.63))
          .frame(width: CGFloat(2 + index % 3), height: CGFloat(2 + index % 3))
          .position(
            x: geometry.size.width * CGFloat(0.24 + Double((index * 37) % 68) / 100),
            y: geometry.size.height * CGFloat(0.12 + Double((index * 23) % 70) / 100)
          )
          .shadow(color: color.opacity(intensity * 0.8), radius: 4)
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

private extension Color {
  init(themeHex: String) {
    let components = ThemeColorCodec.components(themeHex) ?? (red: 0.5, green: 0.5, blue: 0.5)
    self.init(red: components.red, green: components.green, blue: components.blue)
  }

  var themeHexString: String {
    guard let color = NSColor(self).usingColorSpace(.sRGB) else { return "#808080" }
    return String(
      format: "#%02X%02X%02X",
      Int((color.redComponent * 255).rounded()),
      Int((color.greenComponent * 255).rounded()),
      Int((color.blueComponent * 255).rounded())
    )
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
  @State private var artworkDrafts: [ThemeArtworkRole: LegacyThemeArtworkDraft]

  init(selection: ImportSelection) {
    self.selection = selection
    let suggested = selection.imageURL.deletingPathExtension().lastPathComponent
    _name = State(initialValue: suggested.isEmpty ? "我的主题" : suggested)
    _artworkDrafts = State(initialValue: Dictionary(uniqueKeysWithValues:
      ThemeArtworkRole.allCases.map { role in
        (role, LegacyThemeArtworkDraft(role: role, imageURL: selection.imageURL))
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

  private var selectedDraft: LegacyThemeArtworkDraft? { artworkDrafts[selectedRole] }

  private var previewArtworks: [ThemeArtworkRole: ThemeArtworkPreview] {
    Dictionary(uniqueKeysWithValues: artworkDrafts.map { role, draft in
      (role, ThemeArtworkPreview(
        image: draft.previewAsset?.image,
        analysis: draft.previewAsset?.analysis,
        focus: draft.effectiveFocus,
        aspectRatio: draft.aspectRatio,
        zoom: draft.zoom,
        effects: nil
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
    guard let url = model.selectThemeImage(
      title: "选择\(role.title)",
      purpose: "标准主题「\(role.title)」"
    ) else { return }
    artworkDrafts[role] = LegacyThemeArtworkDraft(role: role, imageURL: url)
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
