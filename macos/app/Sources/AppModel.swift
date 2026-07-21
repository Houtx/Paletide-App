import AppKit
import Foundation
import UniformTypeIdentifiers

@MainActor
final class AppModel: ObservableObject {
  static let officialWebsiteURL = URL(string: "https://paletide.haoyunqiankun.com/")!

  @Published var selectedSection: AppSection = .themes
  @Published var themes: [ThemeItem] = []
  @Published var status: EngineStatus = .off
  @Published var activeThemeID: String?
  @Published var selectedThemeID: String?
  @Published var isBusy = false
  @Published var operationTitle = ""
  @Published var notice: UserNotice?
  @Published var toast: String?
  @Published var pendingImport: ImportSelection?
  @Published var pendingThemeEditor: ThemeEditorSession?
  @Published var pendingCompositionEditor: ThemeCompositionEditorSession?
  @Published var diagnosticsText = ""
  @Published var showsDiagnostics = false
  @Published var canCancelOperation = true
  @Published var licenseCleanupNeedsRestart = false
  @Published var updateState: AppUpdateState
  @Published private(set) var updateBannerDismissed = false
  @Published var licenseState = LicenseState(
    status: .verificationRequired,
    authorized: false,
    message: "正在读取授权状态；如 macOS 询问是否允许访问钥匙串，请选择允许",
    installationID: "",
    maskedKey: "",
    licenseExpiresAt: nil,
    lastCheckedAt: nil,
    onlineLeaseExpiresAt: nil,
    offlineAvailableUntil: nil
  )

  let engine: EngineController
  let licenseController: LicenseController
  let updateController: any AppUpdateChecking
  private var monitorStarted = false
  private var cancellationRequested = false
  private var legacyAppCleanupOffered = false
  private var lastLicenseRefreshAttempt = Date.distantPast

  init(
    engine: EngineController = EngineController(),
    licenseController: LicenseController = LicenseController(),
    updateController: any AppUpdateChecking = UpdateController(),
    startsMonitoring: Bool = true
  ) {
    self.engine = engine
    self.licenseController = licenseController
    self.updateController = updateController
    updateState = .idle(currentVersion: updateController.currentVersion)
    if startsMonitoring {
      Task { [weak self] in await self?.monitor() }
    }
  }

  var componentSetupState: ComponentSetupState {
    ComponentSetupState(
      isInstalled: engine.isInstalled,
      needsSetup: engine.needsInstallOrUpdate,
      installedVersion: engine.installedVersion
    )
  }
  var needsSetup: Bool { componentSetupState.blocksThemeApplication }
  var isCodexInstalled: Bool { engine.codexApplicationURL != nil }
  var isCodexReady: Bool { isCodexInstalled && engine.codexConfigExists }
  var isLicensed: Bool { licenseState.authorized }
  var isCheckingForUpdates: Bool { updateState.phase == .checking }
  var shouldShowUpdateBanner: Bool {
    updateState.isUpdateAvailable && !updateBannerDismissed
  }

  var selectedTheme: ThemeItem? {
    themes.first { $0.libraryID == selectedThemeID }
  }

  var setupButtonTitle: String { componentSetupState.actionTitle }

  var openCodexButtonTitle: String {
    engine.codexApplicationURL?.deletingPathExtension().lastPathComponent == "ChatGPT"
      ? "打开 ChatGPT"
      : "打开 Codex"
  }

  func monitor() async {
    guard !monitorStarted else { return }
    monitorStarted = true
    await refresh()
    Task { [weak self] in await self?.checkForUpdates(manual: false) }
    licenseState = await licenseController.currentState()
    await refreshLicenseInBackground(force: true)
    await enforceLicenseOnRuntimeIfNeeded()
    offerLegacyAppCleanupIfNeeded()
    while !Task.isCancelled {
      try? await Task.sleep(nanoseconds: 3_000_000_000)
      guard !Task.isCancelled else { break }
      if !isBusy {
        await refreshLicenseInBackground(force: false)
        status = await engine.status()
        activeThemeID = engine.activeThemeID()
        await enforceLicenseOnRuntimeIfNeeded()
      }
    }
  }

  func refresh() async {
    themes = engine.themes()
    activeThemeID = engine.activeThemeID()
    status = await engine.status()
    if let selectedThemeID, themes.contains(where: { $0.libraryID == selectedThemeID }) {
      return
    }
    selectedThemeID = themes.first(where: { $0.metadataID == activeThemeID })?.libraryID
      ?? themes.first?.libraryID
  }

  func installComponents() async {
    guard requireLicense() else { return }
    let actionTitle = setupButtonTitle
    guard beginOperation("正在\(actionTitle)…") else { return }
    defer { endOperation() }
    do {
      try await prepareEngine()
      try requireNotCancelled()
      await refresh()
      try requireNotCancelled()
      showToast(actionTitle == "安装组件" ? "安装完成" : "组件已就绪")
    } catch {
      present(error, operation: actionTitle)
    }
  }

  func applyTheme(_ theme: ThemeItem) async {
    guard requireLicense() else { return }
    guard requireComponentsReady() else { return }
    guard beginOperation("正在应用「\(theme.name)」…") else { return }
    defer { endOperation() }
    do {
      let currentStatus = await engine.status(deep: true)
      try requireNotCancelled()
      try await prepareRestartWhenNeeded(for: currentStatus)
      try requireNotCancelled()
      try await engine.applyTheme(libraryID: theme.libraryID)
      try requireNotCancelled()
      selectedThemeID = theme.libraryID
      await refresh()
      try requireNotCancelled()
      showToast("已应用「\(theme.name)」")
    } catch {
      present(error, operation: "应用主题")
    }
  }

  func startSkin() async {
    guard requireLicense() else { return }
    guard requireComponentsReady() else { return }
    guard beginOperation("正在启用主题…") else { return }
    defer { endOperation() }
    do {
      let currentStatus = await engine.status(deep: true)
      try requireNotCancelled()
      try await prepareRestartWhenNeeded(for: currentStatus)
      try requireNotCancelled()
      try await engine.start()
      try requireNotCancelled()
      await refresh()
      try requireNotCancelled()
      showToast("主题已启用")
    } catch {
      present(error, operation: "启用主题")
    }
  }

  func pauseSkin() async {
    guard engine.canPause, beginOperation("正在暂停主题…") else { return }
    defer { endOperation() }
    do {
      try await engine.pause()
      try requireNotCancelled()
      await refresh()
      try requireNotCancelled()
      showToast("主题已暂停")
    } catch {
      present(error, operation: "暂停主题")
    }
  }

  func restoreOfficialAppearance() async {
    guard engine.canRestore else { return }
    let restartCodex = engine.isCodexRunning
    let message = restartCodex
      ? "Codex 将关闭并以官方外观重新打开。未发送的输入可能丢失。"
      : "将移除当前主题，下次打开 Codex 时使用官方外观。"
    guard confirm(
      title: "恢复官方外观？",
      message: message,
      confirmTitle: "恢复"
    ) else { return }

    guard beginOperation("正在恢复官方外观…") else { return }
    defer { endOperation() }
    do {
      if restartCodex { try await terminateCodexIfNeeded() }
      try requireNotCancelled()
      try await engine.restore(restartCodex: restartCodex)
      try requireNotCancelled()
      await refresh()
      try requireNotCancelled()
      licenseCleanupNeedsRestart = false
      showToast("已恢复官方外观")
    } catch {
      present(error, operation: "恢复官方外观")
    }
  }

  func chooseImage() {
    guard requireLicense() else { return }
    guard let url = selectThemeImage(
      title: "选择主题图片",
      purpose: "标准主题初始图片"
    ) else { return }
    let suggested = url.deletingPathExtension().lastPathComponent
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let draft = ThemeEditorDraft.newTheme(
      imageURL: url,
      suggestedName: suggested.isEmpty ? "我的主题" : suggested
    )
    pendingThemeEditor = ThemeEditorSession(origin: .create, draft: draft)
  }

  func createCompositionTheme(template: ThemeCompositionTemplate) {
    guard requireLicense() else { return }
    guard let sourceTheme = selectedTheme ?? themes.first else {
      notice = UserNotice(
        kind: .error,
        title: "缺少基础画面",
        message: "请先导入或选择一套标准主题，作为任务页的安静背景。"
      )
      return
    }
    let draft = ThemeCompositionDraft.newTheme(
      template: template,
      taskBackgroundURL: sourceTheme.artworkURL(for: .taskBackground),
      suggestedName: template.defaultThemeName
    )
    pendingCompositionEditor = ThemeCompositionEditorSession(origin: .create, draft: draft)
  }

  func createCompositionCopy(_ theme: ThemeItem) {
    guard requireLicense() else { return }
    pendingCompositionEditor = ThemeCompositionEditorSession(
      origin: .duplicate(sourceLibraryID: theme.libraryID),
      draft: .from(theme: theme, duplicate: true)
    )
  }

  func editTheme(_ theme: ThemeItem) {
    if !requireLicense() { return }
    if theme.kind == .composition {
      pendingCompositionEditor = ThemeCompositionEditorSession(
        origin: .edit(libraryID: theme.libraryID),
        draft: .from(theme: theme, duplicate: false)
      )
      return
    }
    if theme.isBuiltIn {
      duplicateTheme(theme)
      return
    }
    pendingThemeEditor = ThemeEditorSession(
      origin: .edit(libraryID: theme.libraryID),
      draft: .from(theme: theme, duplicate: false)
    )
  }

  func duplicateTheme(_ theme: ThemeItem) {
    if !requireLicense() { return }
    if theme.kind == .composition {
      createCompositionCopy(theme)
      return
    }
    pendingThemeEditor = ThemeEditorSession(
      origin: .duplicate(sourceLibraryID: theme.libraryID),
      draft: .from(theme: theme, duplicate: true)
    )
  }

  func cancelThemeEditor() {
    guard !isBusy else { return }
    pendingThemeEditor = nil
  }

  func cancelCompositionEditor() {
    guard !isBusy else { return }
    pendingCompositionEditor = nil
  }

  func saveThemeEditor(
    draft source: ThemeEditorDraft,
    origin requestedOrigin: ThemeEditorOrigin,
    apply: Bool
  ) async {
    let origin = pendingThemeEditor?.origin ?? requestedOrigin
    let draft = source.normalized
    guard !draft.name.isEmpty else {
      notice = UserNotice(kind: .error, title: "需要主题名称", message: "请输入一个主题名称。")
      return
    }
    guard await preflightThemeImages(in: draft) else { return }
    guard requireLicense() else {
      return
    }
    if apply, !requireComponentsReady() { return }
    let action = apply ? "保存并应用主题" : "保存主题"
    guard beginOperation(apply ? "正在保存并应用「\(draft.name)」…" : "正在保存「\(draft.name)」…") else {
      return
    }
    defer { endOperation() }
    let saveBaseline = ThemeSaveBaseline(
      libraryIDs: Set(themes.map(\.libraryID)),
      modifiedAtByLibraryID: Dictionary(
        uniqueKeysWithValues: themes.map { ($0.libraryID, $0.modifiedAt) }
      )
    )
    do {
      if apply {
        let currentStatus = await engine.status(deep: true)
        try requireNotCancelled()
        try await prepareRestartWhenNeeded(for: currentStatus)
        try requireNotCancelled()
      }
      try await engine.saveTheme(draft: draft, origin: origin, apply: apply)
      try requireNotCancelled()
      await refresh()
      try requireNotCancelled()
      switch origin {
      case .edit(let libraryID):
        selectedThemeID = libraryID
      case .create, .duplicate:
        selectedThemeID = themes.first(where: { !saveBaseline.libraryIDs.contains($0.libraryID) })?.libraryID
          ?? themes.first(where: { $0.name == draft.name })?.libraryID
          ?? selectedThemeID
      }
      pendingThemeEditor = nil
      showToast(apply ? "「\(draft.name)」已保存并应用" : "「\(draft.name)」已保存；应用后生效")
    } catch {
      await refresh()
      let currentModifiedAt = Dictionary(
        uniqueKeysWithValues: themes.map { ($0.libraryID, $0.modifiedAt) }
      )
      if let savedLibraryID = saveBaseline.savedLibraryID(
        after: currentModifiedAt,
        origin: origin
      ), let savedTheme = themes.first(where: { $0.libraryID == savedLibraryID }) {
        selectedThemeID = savedTheme.libraryID
        if apply {
          pendingThemeEditor = ThemeEditorSession(
            origin: .edit(libraryID: savedTheme.libraryID),
            draft: draft,
            id: pendingThemeEditor?.id ?? UUID()
          )
          notice = UserNotice(
            kind: .information,
            title: "主题已保存，但应用失败",
            message: "「\(savedTheme.name)」已保存在主题库中，但还没有应用。编辑窗口会继续保留，请检查后再次点击“保存并应用”。"
          )
        } else {
          pendingThemeEditor = nil
          showToast("「\(savedTheme.name)」已保存；应用后生效")
        }
        return
      }
      present(error, operation: action)
    }
  }

  func saveCompositionEditor(
    draft source: ThemeCompositionDraft,
    origin requestedOrigin: ThemeEditorOrigin,
    apply: Bool
  ) async {
    let origin = pendingCompositionEditor?.origin ?? requestedOrigin
    let draft = source.normalized
    guard !draft.name.isEmpty else {
      notice = UserNotice(kind: .error, title: "需要主题名称", message: "请输入一个主题名称。")
      return
    }
    guard await preflightThemeImages(in: source) else { return }
    guard requireLicense() else { return }
    if apply, !requireComponentsReady() { return }

    let action = apply ? "保存并应用设计师主题" : "保存设计师主题"
    guard beginOperation(
      apply ? "正在生成并应用「\(draft.name)」…" : "正在生成「\(draft.name)」…"
    ) else { return }
    defer { endOperation() }

    let saveBaseline = ThemeSaveBaseline(
      libraryIDs: Set(themes.map(\.libraryID)),
      modifiedAtByLibraryID: Dictionary(
        uniqueKeysWithValues: themes.map { ($0.libraryID, $0.modifiedAt) }
      )
    )
    do {
      if apply {
        let currentStatus = await engine.status(deep: true)
        try requireNotCancelled()
        try await prepareRestartWhenNeeded(for: currentStatus)
        try requireNotCancelled()
      }
      try await engine.saveCompositionTheme(draft: draft, origin: origin, apply: apply)
      try requireNotCancelled()
      await refresh()
      try requireNotCancelled()
      switch origin {
      case .edit(let libraryID):
        selectedThemeID = libraryID
      case .create, .duplicate:
        selectedThemeID = themes.first(where: { !saveBaseline.libraryIDs.contains($0.libraryID) })?.libraryID
          ?? themes.first(where: { $0.name == draft.name })?.libraryID
          ?? selectedThemeID
      }
      pendingCompositionEditor = nil
      showToast(apply ? "「\(draft.name)」已保存并应用" : "「\(draft.name)」已保存；应用后生效")
    } catch {
      await refresh()
      let currentModifiedAt = Dictionary(
        uniqueKeysWithValues: themes.map { ($0.libraryID, $0.modifiedAt) }
      )
      if let savedLibraryID = saveBaseline.savedLibraryID(
        after: currentModifiedAt,
        origin: origin
      ), let savedTheme = themes.first(where: { $0.libraryID == savedLibraryID }) {
        selectedThemeID = savedTheme.libraryID
        if apply {
          pendingCompositionEditor = ThemeCompositionEditorSession(
            origin: .edit(libraryID: savedTheme.libraryID),
            draft: draft,
            id: pendingCompositionEditor?.id ?? UUID()
          )
          notice = UserNotice(
            kind: .information,
            title: "主题已保存，但应用失败",
            message: "「\(savedTheme.name)」已保存在主题库中，但还没有应用。编辑窗口会继续保留，请检查后再次点击“保存并应用”。"
          )
        } else {
          pendingCompositionEditor = nil
          showToast("「\(savedTheme.name)」已保存；应用后生效")
        }
        return
      }
      present(error, operation: action)
    }
  }

  func selectThemeImage(title: String, purpose: String) -> URL? {
    let panel = NSOpenPanel()
    panel.title = title
    panel.prompt = "选择"
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    var types: [UTType] = [.png, .jpeg, .heic, .tiff]
    if let webP = UTType(filenameExtension: "webp") { types.append(webP) }
    panel.allowedContentTypes = types
    guard panel.runModal() == .OK, let url = panel.url else { return nil }

    do {
      _ = try ThemeImageValidator.validate(url, purpose: purpose)
    } catch {
      presentImageValidationError(error, title: "无法使用所选图片")
      return nil
    }
    return url
  }

  func importTheme(from _: ImportSelection, options: ThemeImportOptions) async {
    let trimmedName = options.name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedName.isEmpty else {
      notice = UserNotice(kind: .error, title: "需要主题名称", message: "请输入一个主题名称。")
      return
    }
    guard await preflightThemeImages(in: options) else { return }
    guard requireLicense() else { return }
    guard requireComponentsReady() else { return }
    guard beginOperation("正在生成主题…") else { return }
    defer { endOperation() }
    do {
      let currentStatus = await engine.status(deep: true)
      try requireNotCancelled()
      try await prepareRestartWhenNeeded(for: currentStatus)
      try requireNotCancelled()
      let normalized = ThemeImportOptions(
        name: String(trimmedName.prefix(80)),
        appearance: options.appearance,
        safeArea: options.safeArea,
        taskMode: options.taskMode,
        artworks: options.artworks
      )
      try await engine.importTheme(options: normalized)
      try requireNotCancelled()
      pendingImport = nil
      await refresh()
      try requireNotCancelled()
      selectedThemeID = themes.first(where: { $0.name == normalized.name })?.libraryID
      showToast("「\(normalized.name)」已保存并应用")
    } catch {
      present(error, operation: "导入主题")
    }
  }

  func deleteTheme(_ theme: ThemeItem) {
    guard !theme.isBuiltIn else { return }
    if activeThemeID == theme.metadataID {
      notice = UserNotice(
        kind: .information,
        title: "当前主题正在使用",
        message: "请先切换到其他主题，再删除「\(theme.name)」。"
      )
      return
    }
    guard confirm(
      title: "删除「\(theme.name)」？",
      message: "这会删除该主题的本地副本。",
      confirmTitle: "删除"
    ) else { return }
    do {
      try engine.deleteTheme(theme)
      themes = engine.themes()
      selectedThemeID = themes.first?.libraryID
      showToast("主题已删除")
    } catch {
      present(error, operation: "删除主题")
    }
  }

  func runDiagnostics() async {
    guard engine.canDiagnose, beginOperation("正在检查运行环境…") else { return }
    defer { endOperation() }
    do {
      let currentStatus = await engine.status(deep: true)
      try requireNotCancelled()
      let report = await engine.diagnosticReport(status: currentStatus)
      try requireNotCancelled()
      diagnosticsText = report + [
        "",
        "授权状态：\(licenseState.status.rawValue)",
      ].joined(separator: "\n")
      showsDiagnostics = true
    } catch {
      present(error, operation: "运行检查")
    }
  }

  func cancelCurrentOperation() {
    guard isBusy, !cancellationRequested else { return }
    cancellationRequested = true
    operationTitle = "正在取消…"
    engine.cancelCurrentCommand()
  }

  func openSupportFolder() {
    try? FileManager.default.createDirectory(at: engine.stateRootURL, withIntermediateDirectories: true)
    NSWorkspace.shared.open(engine.stateRootURL)
  }

  func checkForUpdates(manual: Bool = true) async {
    guard !isCheckingForUpdates else { return }
    let previousLatestVersion = updateState.latestVersion
    updateState = updateState.checking()
    do {
      let result = try await updateController.check()
      updateState = updateState.completed(with: result)
      if !result.isUpdateAvailable {
        updateBannerDismissed = false
      } else if manual || previousLatestVersion != result.latestVersion {
        updateBannerDismissed = false
      }
      if manual {
        showToast(
          result.isUpdateAvailable
            ? "发现 Paletide v\(result.latestVersion)"
            : "当前已是最新版本"
        )
      }
    } catch {
      updateState = updateState.failed(message: error.localizedDescription)
    }
  }

  func showUpdateDetails() {
    selectedSection = .about
    showMainWindow()
  }

  func dismissUpdateBanner() {
    updateBannerDismissed = true
  }

  func openUpdateDownload() {
    let url = updateController.downloadURL
    guard UpdateController.isTrustedDownloadURL(url), NSWorkspace.shared.open(url) else {
      notice = UserNotice(
        kind: .error,
        title: "无法打开下载链接",
        message: "请检查默认浏览器设置后重试。"
      )
      return
    }
  }

  func openOfficialWebsite() {
    guard NSWorkspace.shared.open(Self.officialWebsiteURL) else {
      notice = UserNotice(
        kind: .error,
        title: "无法打开官网",
        message: "请检查默认浏览器设置后重试。"
      )
      return
    }
  }

  func activateLicense(_ submittedKey: String) async {
    guard beginOperation("正在验证授权…", cancellable: false) else { return }
    defer { endOperation() }
    let next = await licenseController.activate(submittedKey)
    do {
      try requireNotCancelled()
      licenseState = next
      lastLicenseRefreshAttempt = Date()
      if next.authorized {
        licenseCleanupNeedsRestart = false
        showToast("授权已激活")
      } else {
        notice = UserNotice(kind: .error, title: "激活未完成", message: next.message)
      }
    } catch {
      present(error, operation: "激活授权")
    }
  }

  func refreshLicenseManually() async {
    guard beginOperation("正在刷新授权…", cancellable: false) else { return }
    defer { endOperation() }
    let next = await licenseController.refresh()
    do {
      try requireNotCancelled()
      licenseState = next
      lastLicenseRefreshAttempt = Date()
      if next.authorized {
        showToast(next.status == .offlineGrace ? "已进入离线宽限" : "授权已刷新")
      } else {
        await enforceLicenseOnRuntimeIfNeeded()
        notice = UserNotice(kind: .error, title: "授权不可用", message: next.message)
      }
    } catch {
      present(error, operation: "刷新授权")
    }
  }

  func clearLocalLicense() async {
    guard confirm(
      title: "移除这台 Mac 上的授权？",
      message: "主题会立即停止。此操作只清除本机数据，不会释放服务器上的设备名额。",
      confirmTitle: "移除本机授权"
    ) else { return }
    guard beginOperation("正在移除本机授权…", cancellable: false) else { return }
    defer { endOperation() }
    if engine.canPause {
      do {
        try await engine.pause()
        let paused = await engine.status(deep: true)
        licenseCleanupNeedsRestart = paused.codexRunning && paused.session == "paused"
          && paused.liveRemoved != true
      } catch {
        licenseCleanupNeedsRestart = engine.isCodexRunning
      }
    }
    licenseState = await licenseController.clear()
    lastLicenseRefreshAttempt = Date.distantPast
    await refresh()
    await enforceLicenseOnRuntimeIfNeeded()
    if licenseState.status == .notActivated {
      showToast("本机授权已移除")
    } else {
      notice = UserNotice(kind: .error, title: "未能移除授权", message: licenseState.message)
    }
  }

  func copyInstallationID() {
    guard !licenseState.installationID.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(licenseState.installationID, forType: .string)
    showToast("匿名设备 ID 已复制")
  }

  func exportDiagnostics() {
    guard !diagnosticsText.isEmpty else { return }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyyMMdd-HHmmss"
    let panel = NSSavePanel()
    panel.title = "导出诊断报告"
    panel.nameFieldStringValue = "Paletide-Diagnostics-\(formatter.string(from: Date())).txt"
    panel.allowedContentTypes = [.plainText]
    guard panel.runModal() == .OK, let url = panel.url else { return }
    do {
      try diagnosticsText.write(to: url, atomically: true, encoding: .utf8)
      showToast("诊断报告已导出")
    } catch {
      notice = UserNotice(kind: .error, title: "无法导出", message: "请选择其他保存位置后重试。")
    }
  }

  func openBundledDocument(_ name: String) {
    let allowed = ["PRIVACY.md", "ASSET_LICENSES.md", "THIRD_PARTY_NOTICES.md", "LICENSE"]
    guard allowed.contains(name) else { return }
    let url = engine.bundledEngineURL.appendingPathComponent(name)
    guard FileManager.default.fileExists(atPath: url.path) else {
      notice = UserNotice(kind: .error, title: "文档不可用", message: "请重新安装当前版本后再试。")
      return
    }
    NSWorkspace.shared.open(url)
  }

  func openCodex() {
    guard let url = engine.codexApplicationURL else {
      notice = UserNotice(
        kind: .error,
        title: "未找到 Codex",
        message: "请先安装官方 Codex 桌面端。"
      )
      return
    }
    NSWorkspace.shared.open(url)
  }

  func showMainWindow() {
    NSApp.activate(ignoringOtherApps: true)
    NSApp.windows.first(where: { $0.canBecomeKey })?.makeKeyAndOrderFront(nil)
  }

  private func offerLegacyAppCleanupIfNeeded() {
    guard !legacyAppCleanupOffered,
      Bundle.main.bundleIdentifier == "com.feiaway.paletide"
    else { return }
    legacyAppCleanupOffered = true

    let legacyURL = URL(fileURLWithPath: "/Applications/Codex Dream Skin.app", isDirectory: true)
    guard FileManager.default.fileExists(atPath: legacyURL.path),
      Bundle(url: legacyURL)?.bundleIdentifier == "com.feiaway.codex-dream-skin"
    else { return }

    guard confirm(
      title: "发现旧版应用",
      message: "Paletide 已经接管原有主题和设置。为避免误打开旧版，建议将「Codex Dream Skin.app」移到废纸篓。",
      confirmTitle: "移到废纸篓"
    ) else { return }

    NSRunningApplication.runningApplications(withBundleIdentifier: "com.feiaway.codex-dream-skin")
      .forEach { $0.terminate() }
    NSWorkspace.shared.recycle([legacyURL]) { [weak self] _, error in
      Task { @MainActor in
        if error == nil {
          self?.showToast("旧版应用已移到废纸篓")
        } else {
          self?.notice = UserNotice(
            kind: .error,
            title: "旧版应用未移除",
            message: "请在「应用程序」中手动删除 Codex Dream Skin.app。这不会影响已保存的主题。"
          )
        }
      }
    }
  }

  private func prepareEngine() async throws {
    guard engine.codexApplicationURL != nil else {
      throw AppPreparationError.codexMissing
    }
    guard engine.codexConfigExists else {
      throw AppPreparationError.configMissing
    }
    try await closeCodexForInstallationIfNeeded()
    guard !cancellationRequested else { throw AppPreparationError.cancelled }
    try await engine.install()
    try requireNotCancelled()
  }

  private func requireLicense() -> Bool {
    guard licenseState.authorized else {
      showMainWindow()
      selectedSection = .license
      notice = UserNotice(
        kind: .information,
        title: "请先激活 Paletide",
        message: licenseState.message.isEmpty ? "请输入有效授权码后继续。" : licenseState.message,
        action: .manageLicense
      )
      return false
    }
    return true
  }

  private func refreshLicenseInBackground(force: Bool) async {
    let now = Date()
    let elapsed = now.timeIntervalSince(lastLicenseRefreshAttempt)
    guard force || elapsed < 0 || elapsed >= LicensePolicy.backgroundRefreshInterval else { return }
    lastLicenseRefreshAttempt = now
    let wasAuthorized = licenseState.authorized
    licenseState = await licenseController.refresh()
    if licenseState.authorized {
      licenseCleanupNeedsRestart = false
    } else {
      if wasAuthorized || selectedSection == .themes { selectedSection = .license }
    }
  }

  private func enforceLicenseOnRuntimeIfNeeded() async {
    guard !licenseState.authorized else {
      licenseCleanupNeedsRestart = false
      return
    }
    let current = await engine.status(deep: true)
    if current.session == "off" {
      licenseCleanupNeedsRestart = false
      return
    }
    if current.session == "paused" {
      licenseCleanupNeedsRestart = current.codexRunning && current.liveRemoved != true
      status = current
      return
    }
    var attemptedPause = false
    if current.session != "paused", engine.canPause {
      attemptedPause = true
      do {
        try await engine.pause()
      } catch {
        licenseCleanupNeedsRestart = engine.isCodexRunning
        return
      }
    }
    status = await engine.status(deep: true)
    activeThemeID = engine.activeThemeID()
    if attemptedPause {
      licenseCleanupNeedsRestart = status.codexRunning && status.session == "paused"
        && status.liveRemoved != true
    }
  }

  private func requireComponentsReady() -> Bool {
    if !isCodexInstalled {
      showMainWindow()
      notice = UserNotice(
        kind: .information,
        title: "请先安装官方 Codex",
        message: "Paletide 需要官方 Codex 桌面端。安装并完成首次设置后，再安装主题组件。"
      )
      return false
    }
    if !engine.codexConfigExists {
      showMainWindow()
      notice = UserNotice(
        kind: .information,
        title: "请先完成 Codex 初始设置",
        message: "请打开 Codex 一次并完成初始设置，然后返回 Paletide 安装主题组件。"
      )
      return false
    }

    let setup = componentSetupState
    guard setup.blocksThemeApplication else { return true }
    showMainWindow()
    notice = UserNotice(
      kind: .information,
      title: setup.promptTitle,
      message: setup.promptMessage,
      action: .installComponents
    )
    return false
  }

  private func preflightThemeImages(in draft: ThemeEditorDraft) async -> Bool {
    await preflightThemeImages(
      ThemeArtworkRole.allCases.map { role in
        let artwork = draft.artworks.artwork(for: role)
        return (artwork.imageURL, "标准主题「\(role.title)」")
      }
    )
  }

  private func preflightThemeImages(in options: ThemeImportOptions) async -> Bool {
    await preflightThemeImages(
      ThemeArtworkRole.allCases.map { role in
        let artwork = options.artworks.artwork(for: role)
        return (artwork.imageURL, "标准主题「\(role.title)」")
      }
    )
  }

  private func preflightThemeImages(in draft: ThemeCompositionDraft) async -> Bool {
    var images: [(URL, String)] = [
      (draft.taskBackground.imageURL, "设计师模式「任务页背景」"),
    ]
    for (index, layer) in draft.composition.layers.enumerated() where layer.type == .image {
      let visibility = layer.visible ? "" : "（已隐藏）"
      let layerName = layer.isBackground && layer.region == .homeBackground
        ? layer.region.title
        : layer.displayName
      let purpose = "设计师模式第 \(index + 1) 个图层「\(layerName)」\(visibility)"
      guard let asset = layer.asset, asset.hasPrefix("/") else {
        notice = UserNotice(
          kind: .error,
          title: "主题图片不可用",
          message: "\(purpose)没有有效的本机图片路径。请重新选择该图层的图片。"
        )
        return false
      }
      images.append((URL(fileURLWithPath: asset), purpose))
    }
    return await preflightThemeImages(images)
  }

  private func preflightThemeImages(_ images: [(URL, String)]) async -> Bool {
    var seenPaths = Set<String>()
    let uniqueImages = images.filter { url, _ in
      seenPaths.insert(url.standardizedFileURL.path).inserted
    }
    guard beginOperation("正在检查主题图片…", cancellable: false) else { return false }
    defer { endOperation() }

    let failure = await Task.detached(priority: .userInitiated) { () -> String? in
      for (url, purpose) in uniqueImages {
        do {
          _ = try ThemeImageValidator.validate(url, purpose: purpose)
        } catch {
          return (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
      }
      return nil
    }.value
    if let failure {
      notice = UserNotice(kind: .error, title: "主题图片不可用", message: failure)
      return false
    }
    return true
  }

  private func presentImageValidationError(_ error: Error, title: String) {
    let detail = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    notice = UserNotice(kind: .error, title: title, message: detail)
  }

  private func closeCodexForInstallationIfNeeded() async throws {
    guard engine.isCodexRunning else { return }
    guard confirm(
      title: "安装前需要退出 Codex",
      message: "请确认没有未发送的输入。",
      confirmTitle: "退出并继续"
    ) else { throw AppPreparationError.cancelled }
    try await terminateCodexIfNeeded()
  }

  private func prepareRestartWhenNeeded(for current: EngineStatus) async throws {
    guard engine.isCodexRunning, !current.cdpOk else { return }
    guard confirm(
      title: "需要重启 Codex",
      message: "应用主题需要重启一次 Codex。未发送的输入可能丢失。",
      confirmTitle: "重启并应用"
    ) else { throw AppPreparationError.cancelled }
    try await terminateCodexIfNeeded()
  }

  private func terminateCodexIfNeeded() async throws {
    let running = NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex")
    guard !running.isEmpty else { return }
    running.forEach { $0.terminate() }
    for _ in 0..<30 {
      try requireNotCancelled()
      if NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex").isEmpty { return }
      try await Task.sleep(nanoseconds: 200_000_000)
    }
    guard confirm(
      title: "Codex 仍在运行",
      message: "需要强制退出才能继续当前操作。",
      confirmTitle: "强制退出"
    ) else { throw AppPreparationError.cancelled }
    NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex")
      .forEach { $0.forceTerminate() }
    for _ in 0..<15 {
      try requireNotCancelled()
      if NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex").isEmpty { return }
      try await Task.sleep(nanoseconds: 200_000_000)
    }
    throw AppPreparationError.codexStillRunning
  }

  private func confirm(title: String, message: String, confirmTitle: String) -> Bool {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = message
    alert.alertStyle = .warning
    alert.addButton(withTitle: confirmTitle)
    alert.addButton(withTitle: "取消")
    return alert.runModal() == .alertFirstButtonReturn
  }

  private func beginOperation(_ title: String, cancellable: Bool = true) -> Bool {
    guard !isBusy else { return false }
    cancellationRequested = false
    isBusy = true
    canCancelOperation = cancellable
    operationTitle = title
    return true
  }

  private func requireNotCancelled() throws {
    guard !cancellationRequested else { throw AppPreparationError.cancelled }
  }

  private func endOperation() {
    isBusy = false
    operationTitle = ""
    cancellationRequested = false
    canCancelOperation = true
  }

  private func showToast(_ message: String) {
    toast = message
    Task { @MainActor [weak self] in
      try? await Task.sleep(nanoseconds: 2_400_000_000)
      if self?.toast == message { self?.toast = nil }
    }
  }

  private func present(_ error: Error, operation: String) {
    if case AppPreparationError.cancelled = error {
      showToast("操作已取消")
      return
    }
    if cancellationRequested {
      showToast("操作已取消")
      return
    }
    let raw = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    let message: String
    if error is ThemeImageValidationError {
      message = raw
    } else if error is EngineCommandError, let detail = detailedImageFailure(in: raw) {
      message = detail
    } else {
      message = friendlyMessage(for: raw)
    }
    notice = UserNotice(kind: .error, title: "\(operation)失败", message: message)
  }

  private func detailedImageFailure(in raw: String) -> String? {
    let markers = [
      "image", "metadata", "png", "jpeg", "jpg", "webp", "heic", "tiff",
      "pixel", "50 mb", "16 mb", "50mp", "16384", "图片", "像素",
    ]
    let lines = raw.split(whereSeparator: \.isNewline).map {
      String($0).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    let includesImageDetail: (String) -> Bool = { line in
      let lower = line.lowercased()
      return markers.contains { lower.contains($0) }
    }
    let line = lines.first(where: { line in
      (line.hasPrefix("Error: ") || line.hasPrefix("Paletide: ")) && includesImageDetail(line)
    }) ?? lines.first(where: { line in
      !line.hasPrefix("at ") && !line.contains("throw new Error") && includesImageDetail(line)
    })
    guard var detail = line else { return nil }
    for prefix in ["Paletide: ", "Error: "] where detail.hasPrefix(prefix) {
      detail.removeFirst(prefix.count)
    }
    return detail
  }

  private func friendlyMessage(for raw: String) -> String {
    let lower = raw.lowercased()
    if lower.contains("official codex") || lower.contains("could not find") {
      return "未找到官方 Codex 桌面端，请安装后重试。"
    }
    if lower.contains("config not found") {
      return "请先打开 Codex 一次，完成初始设置后退出，再重试。"
    }
    if (lower.contains("larger than 50") || lower.contains("larger than 16")
      || lower.contains("metadata is invalid") || lower.contains("could not be used as a theme")),
      let detail = detailedImageFailure(in: raw)
    {
      return detail
    }
    if lower.contains("signature") || lower.contains("signing team") {
      return "Codex 完整性校验失败。请从官方渠道重新安装 Codex。"
    }
    if lower.contains("debug port") || lower.contains("cdp") {
      return "无法连接 Codex 的本地主题会话。请退出 Codex 后再试一次。"
    }
    if lower.contains("timed out") {
      return "操作等待超时，已自动停止。请确认 Codex 已正常打开后重试。"
    }
    if lower.contains("cancel") { return "操作已取消。" }
    return "操作未完成。请在「运行状态」中修复连接或导出诊断报告后重试。"
  }
}

private enum AppPreparationError: LocalizedError {
  case codexMissing
  case configMissing
  case cancelled
  case codexStillRunning

  var errorDescription: String? {
    switch self {
    case .codexMissing: return "The official Codex app could not be found."
    case .configMissing: return "Codex config not found."
    case .cancelled: return "Operation cancelled."
    case .codexStillRunning: return "Codex could not be closed safely."
    }
  }
}
