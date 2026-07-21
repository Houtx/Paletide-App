import AppKit
import Darwin
import Foundation

final class CommandRunner: @unchecked Sendable {
  private let stateLock = NSLock()
  private var activeProcesses: [UUID: Process] = [:]
  private var cancellationGeneration: UInt64 = 0

  func run(
    executableURL: URL,
    arguments: [String],
    currentDirectoryURL: URL? = nil,
    timeoutSeconds: TimeInterval = 120
  ) async throws -> CommandOutput {
    let commandID = UUID()
    let generation = currentCancellationGeneration()
    return try await withCheckedThrowingContinuation { continuation in
      DispatchQueue.global(qos: .userInitiated).async { [self] in
        let fileManager = FileManager.default
        let captureDirectory = fileManager.temporaryDirectory
          .appendingPathComponent("paletide-\(UUID().uuidString)", isDirectory: true)
        let stdoutURL = captureDirectory.appendingPathComponent("stdout.log")
        let stderrURL = captureDirectory.appendingPathComponent("stderr.log")

        do {
          try fileManager.createDirectory(at: captureDirectory, withIntermediateDirectories: true)
          fileManager.createFile(atPath: stdoutURL.path, contents: nil)
          fileManager.createFile(atPath: stderrURL.path, contents: nil)
          let stdoutHandle = try FileHandle(forWritingTo: stdoutURL)
          let stderrHandle = try FileHandle(forWritingTo: stderrURL)
          defer {
            try? stdoutHandle.close()
            try? stderrHandle.close()
            try? fileManager.removeItem(at: captureDirectory)
          }

          let process = Process()
          process.executableURL = executableURL
          process.arguments = arguments
          process.currentDirectoryURL = currentDirectoryURL
          process.standardOutput = stdoutHandle
          process.standardError = stderrHandle
          var environment = ProcessInfo.processInfo.environment
          environment["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin:/usr/local/bin"
          for key in [
            "NODE", "NODE_VERSION", "CODEX_BUNDLE", "CODEX_EXE", "CODEX_VERSION",
            "CODEX_TEAM_ID", "CODEX_APP_BUNDLE", "CODEX_EXPECTED_TEAM_ID",
          ] {
            environment.removeValue(forKey: key)
          }
          process.environment = environment
          try launch(process, commandID: commandID, generation: generation)

          var didTimeOut = false
          let deadline = Date().addingTimeInterval(timeoutSeconds)
          while process.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.05)
          }
          if process.isRunning {
            didTimeOut = true
            if let activeProcess = takeActiveProcess(commandID: commandID) {
              terminateProcessTree(activeProcess)
            }
          }
          process.waitUntilExit()
          removeActiveProcess(commandID: commandID)
          try stdoutHandle.synchronize()
          try stderrHandle.synchronize()

          let stdout = String(data: (try? Data(contentsOf: stdoutURL)) ?? Data(), encoding: .utf8) ?? ""
          var stderr = String(data: (try? Data(contentsOf: stderrURL)) ?? Data(), encoding: .utf8) ?? ""
          if didTimeOut {
            stderr += "\nThe operation timed out after \(Int(timeoutSeconds)) seconds."
          }
          continuation.resume(returning: CommandOutput(
            standardOutput: stdout,
            standardError: stderr,
            exitCode: didTimeOut ? 124 : process.terminationStatus,
            didTimeOut: didTimeOut
          ))
        } catch {
          removeActiveProcess(commandID: commandID)
          try? fileManager.removeItem(at: captureDirectory)
          continuation.resume(throwing: error)
        }
      }
    }
  }

  func cancelCurrent() {
    let processes = takeAllActiveProcessesForCancellation()
    guard !processes.isEmpty else { return }
    DispatchQueue.global(qos: .userInitiated).async { [self] in
      for process in processes { terminateProcessTree(process) }
    }
  }

  private func currentCancellationGeneration() -> UInt64 {
    stateLock.lock()
    defer { stateLock.unlock() }
    return cancellationGeneration
  }

  private func launch(_ process: Process, commandID: UUID, generation: UInt64) throws {
    stateLock.lock()
    defer { stateLock.unlock() }
    guard generation == cancellationGeneration else { throw CancellationError() }
    try process.run()
    activeProcesses[commandID] = process
  }

  private func removeActiveProcess(commandID: UUID) {
    stateLock.lock()
    activeProcesses.removeValue(forKey: commandID)
    stateLock.unlock()
  }

  private func takeActiveProcess(commandID: UUID) -> Process? {
    stateLock.lock()
    defer { stateLock.unlock() }
    return activeProcesses.removeValue(forKey: commandID)
  }

  private func takeAllActiveProcessesForCancellation() -> [Process] {
    stateLock.lock()
    defer { stateLock.unlock() }
    cancellationGeneration &+= 1
    let processes = Array(activeProcesses.values)
    activeProcesses.removeAll()
    return processes
  }

  private func terminateProcessTree(_ process: Process) {
    guard process.isRunning else { return }
    let descendants = descendantPIDs(of: process.processIdentifier)
    for pid in descendants.reversed() { Darwin.kill(pid, SIGTERM) }
    if process.isRunning { process.terminate() }
    Thread.sleep(forTimeInterval: 0.35)
    for pid in descendants.reversed() where Darwin.kill(pid, 0) == 0 {
      Darwin.kill(pid, SIGKILL)
    }
    if process.isRunning { Darwin.kill(process.processIdentifier, SIGKILL) }
  }

  private func descendantPIDs(of rootPID: Int32) -> [Int32] {
    let process = Process()
    let pipe = Pipe()
    process.executableURL = URL(fileURLWithPath: "/bin/ps")
    process.arguments = ["-axo", "pid=,ppid="]
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return [] }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard let text = String(data: data, encoding: .utf8) else { return [] }

    var children: [Int32: [Int32]] = [:]
    for line in text.split(whereSeparator: \Character.isNewline) {
      let fields = line.split(whereSeparator: \Character.isWhitespace)
      guard fields.count == 2, let pid = Int32(fields[0]), let parent = Int32(fields[1]) else { continue }
      children[parent, default: []].append(pid)
    }
    var result: [Int32] = []
    var queue = children[rootPID] ?? []
    while let pid = queue.first {
      queue.removeFirst()
      result.append(pid)
      queue.append(contentsOf: children[pid] ?? [])
    }
    return result
  }
}

final class EngineController {
  static let requiredExecutableScripts = [
    "start-dream-skin-macos.sh",
    "switch-theme-macos.sh",
    "pause-dream-skin-macos.sh",
    "restore-dream-skin-macos.sh",
    "doctor-macos.sh",
    "load-image-theme-macos.sh",
  ]
  static let requiredComponentFiles = [
    "VERSION",
    "scripts/common-macos.sh",
    "scripts/image-metadata.mjs",
    "scripts/injector.mjs",
    "scripts/license-check.mjs",
    "scripts/license-lease.mjs",
    "scripts/stage-theme.mjs",
    "scripts/theme-config.mjs",
    "scripts/theme-schema.mjs",
    "scripts/theme-transaction.mjs",
    "scripts/write-theme.mjs",
    "assets/theme.json",
    "assets/renderer-inject.js",
    "assets/dream-skin.css",
    "assets/license-public-key.pem",
  ]

  let bundledEngineURL: URL
  let installedEngineURL: URL
  let stateRootURL: URL
  let themesURL: URL
  let activeThemeURL: URL

  private let fileManager = FileManager.default
  private let decoder = JSONDecoder()
  private let encoder: JSONEncoder = {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    return encoder
  }()
  private let commandRunner = CommandRunner()

  init(bundle: Bundle = .main) {
    let home = fileManager.homeDirectoryForCurrentUser
    bundledEngineURL = (bundle.resourceURL ?? bundle.bundleURL)
      .appendingPathComponent("engine", isDirectory: true)
    // Keep the pre-Paletide engine and state locations so upgrades retain all
    // saved themes and can stop an already-running legacy watcher safely.
    installedEngineURL = home
      .appendingPathComponent(".codex/codex-dream-skin-studio", isDirectory: true)
    stateRootURL = home
      .appendingPathComponent("Library/Application Support/CodexDreamSkinStudio", isDirectory: true)
    themesURL = stateRootURL.appendingPathComponent("themes", isDirectory: true)
    activeThemeURL = stateRootURL.appendingPathComponent("theme", isDirectory: true)
  }

  init(bundledEngineURL: URL, installedEngineURL: URL, stateRootURL: URL) {
    self.bundledEngineURL = bundledEngineURL
    self.installedEngineURL = installedEngineURL
    self.stateRootURL = stateRootURL
    themesURL = stateRootURL.appendingPathComponent("themes", isDirectory: true)
    activeThemeURL = stateRootURL.appendingPathComponent("theme", isDirectory: true)
  }

  var bundledVersion: String {
    readVersion(at: bundledEngineURL) ?? ""
  }

  var installedVersion: String {
    readVersion(at: installedEngineURL) ?? ""
  }

  var isInstalled: Bool {
    Self.isCompleteComponentInstallation(at: installedEngineURL, fileManager: fileManager)
  }

  static func isCompleteComponentInstallation(
    at root: URL,
    fileManager: FileManager = .default
  ) -> Bool {
    requiredExecutableScripts.allSatisfy {
      fileManager.isExecutableFile(atPath: root.appendingPathComponent("scripts/\($0)").path)
    } && requiredComponentFiles.allSatisfy {
      fileManager.fileExists(atPath: root.appendingPathComponent($0).path)
    }
  }

  static func componentInstallationMatches(
    bundledRoot: URL,
    installedRoot: URL,
    fileManager: FileManager = .default
  ) -> Bool {
    guard isCompleteComponentInstallation(at: bundledRoot, fileManager: fileManager),
      isCompleteComponentInstallation(at: installedRoot, fileManager: fileManager)
    else { return false }
    let paths = Set(requiredComponentFiles + requiredExecutableScripts.map { "scripts/\($0)" })
    return paths.allSatisfy { path in
      let bundled = bundledRoot.appendingPathComponent(path)
      let installed = installedRoot.appendingPathComponent(path)
      guard let bundledData = try? Data(contentsOf: bundled, options: .mappedIfSafe),
        let installedData = try? Data(contentsOf: installed, options: .mappedIfSafe)
      else { return false }
      return bundledData == installedData
    }
  }

  var needsInstallOrUpdate: Bool {
    !isInstalled
      || bundledVersion.isEmpty
      || installedVersion != bundledVersion
      || !Self.componentInstallationMatches(
        bundledRoot: bundledEngineURL,
        installedRoot: installedEngineURL,
        fileManager: fileManager
      )
  }

  var codexApplicationURL: URL? {
    if let located = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.openai.codex") {
      return located
    }
    let candidates = [
      "/Applications/ChatGPT.app",
      "\(fileManager.homeDirectoryForCurrentUser.path)/Applications/ChatGPT.app",
      "/Applications/Codex.app",
      "\(fileManager.homeDirectoryForCurrentUser.path)/Applications/Codex.app",
    ]
    return candidates.map(URL.init(fileURLWithPath:)).first { fileManager.fileExists(atPath: $0.path) }
  }

  var codexConfigExists: Bool {
    fileManager.fileExists(atPath: fileManager.homeDirectoryForCurrentUser
      .appendingPathComponent(".codex/config.toml").path)
  }

  var isCodexRunning: Bool {
    !NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex").isEmpty
  }

  var canRestore: Bool { availableScript("restore-dream-skin-macos.sh") != nil }

  var canPause: Bool { availableScript("pause-dream-skin-macos.sh") != nil }

  var canDiagnose: Bool { availableScript("doctor-macos.sh") != nil }

  func install() async throws {
    let script = bundledEngineURL.appendingPathComponent("scripts/install-dream-skin-macos.sh")
    guard fileManager.fileExists(atPath: script.path) else {
      throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: script.path])
    }
    let result = try await commandRunner.run(
      executableURL: URL(fileURLWithPath: "/bin/bash"),
      arguments: [script.path, "--no-launchers", "--no-launch"],
      currentDirectoryURL: bundledEngineURL,
      timeoutSeconds: 90
    )
    try requireSuccess(result, operation: "安装组件")
  }

  func status(deep: Bool = false) async -> EngineStatus {
    guard let script = availableScript("status-dream-skin-macos.sh") else { return .off }
    var arguments = [script.path, "--json"]
    if deep { arguments.append("--deep") }
    guard let result = try? await commandRunner.run(
      executableURL: URL(fileURLWithPath: "/bin/bash"),
      arguments: arguments,
      currentDirectoryURL: script.deletingLastPathComponent().deletingLastPathComponent(),
      timeoutSeconds: deep ? 8 : 5
    ), result.exitCode == 0,
      let data = result.standardOutput.data(using: .utf8),
      let value = try? decoder.decode(EngineStatus.self, from: data)
    else { return .off }
    return value
  }

  func themes() -> [ThemeItem] {
    let localThemes = loadThemes(at: themesURL)
    let bundledPresets = loadThemes(
      at: bundledEngineURL.appendingPathComponent("presets", isDirectory: true)
    ).filter(\.isBuiltIn)

    var themesByLibraryID = Dictionary(
      uniqueKeysWithValues: localThemes.map { ($0.libraryID, $0) }
    )
    for preset in bundledPresets {
      themesByLibraryID[preset.libraryID] = preset
    }

    let preferredOrder = [
      "preset-romantic-rose",
      "preset-midnight-aurora",
      "preset-sakura-dawn",
      "preset-amber-dusk",
      "preset-forest-mist",
      "preset-cyber-neon",
    ]
    let order = Dictionary(uniqueKeysWithValues: preferredOrder.enumerated().map { ($1, $0) })

    return Array(themesByLibraryID.values)
      .sorted { left, right in
        if left.isBuiltIn != right.isBuiltIn { return left.isBuiltIn }
        if left.isBuiltIn {
          return (order[left.libraryID] ?? Int.max) < (order[right.libraryID] ?? Int.max)
        }
        return left.modifiedAt > right.modifiedAt
      }
  }

  func activeThemeID() -> String? {
    let metadataURL = activeThemeURL.appendingPathComponent("theme.json")
    guard let data = try? Data(contentsOf: metadataURL),
      let metadata = try? decoder.decode(ThemeMetadata.self, from: data)
    else { return nil }
    return metadata.id
  }

  func applyTheme(libraryID: String) async throws {
    try validateLibraryID(libraryID)
    let script = installedScript("switch-theme-macos.sh")
    let result = try await commandRunner.run(
      executableURL: URL(fileURLWithPath: "/bin/bash"),
      arguments: [script.path, "--id", libraryID],
      currentDirectoryURL: installedEngineURL,
      timeoutSeconds: 110
    )
    try requireSuccess(result, operation: "应用主题")
  }

  func importTheme(options: ThemeImportOptions) async throws {
    let script = installedScript("load-image-theme-macos.sh")
    var arguments = [
      script.path,
      "--file", options.artworks.homeBackground.imageURL.path,
      "--name", options.name,
      "--appearance", options.appearance.rawValue,
      "--safe-area", options.safeArea.rawValue,
      "--task-mode", options.taskMode.rawValue,
    ]
    for role in ThemeArtworkRole.allCases {
      let artwork = options.artworks.artwork(for: role)
      arguments.append(contentsOf: artwork.commandLineArguments(for: role))
    }
    let result = try await commandRunner.run(
      executableURL: URL(fileURLWithPath: "/bin/bash"),
      arguments: arguments,
      currentDirectoryURL: installedEngineURL,
      timeoutSeconds: 110
    )
    try requireSuccess(result, operation: "导入主题")
  }

  func saveTheme(
    draft: ThemeEditorDraft,
    origin: ThemeEditorOrigin,
    apply: Bool
  ) async throws {
    let normalized = draft.normalized
    guard !normalized.name.isEmpty else {
      throw CocoaError(.validationMissingMandatoryProperty)
    }
    switch origin {
    case .create:
      break
    case .edit(let libraryID):
      try validateLibraryID(libraryID)
      guard libraryID.hasPrefix("custom-") else {
        throw CocoaError(.fileWriteNoPermission)
      }
    case .duplicate(let sourceLibraryID):
      try validateLibraryID(sourceLibraryID)
    }
    for artwork in normalized.artworks.all {
      guard artwork.imageURL.isFileURL,
        artwork.imageURL.path.hasPrefix("/"),
        fileManager.isReadableFile(atPath: artwork.imageURL.path)
      else {
        throw CocoaError(.fileReadNoSuchFile, userInfo: [NSFilePathErrorKey: artwork.imageURL.path])
      }
    }

    let request = ThemeOptionsRequest(origin: origin, draft: normalized, apply: apply)
    let requestURL = fileManager.temporaryDirectory
      .appendingPathComponent("paletide-theme-options-\(UUID().uuidString).json")
    defer { try? fileManager.removeItem(at: requestURL) }
    let data = try encoder.encode(request)
    try data.write(to: requestURL, options: [.atomic])
    try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: requestURL.path)

    let script: URL
    if apply {
      script = installedScript("load-image-theme-macos.sh")
    } else if let available = availableScript("load-image-theme-macos.sh") {
      script = available
    } else {
      throw CocoaError(.fileNoSuchFile)
    }
    let result = try await commandRunner.run(
      executableURL: URL(fileURLWithPath: "/bin/bash"),
      arguments: [script.path, "--options-json", requestURL.path],
      currentDirectoryURL: script.deletingLastPathComponent().deletingLastPathComponent(),
      timeoutSeconds: 110
    )
    try requireSuccess(result, operation: apply ? "保存并应用主题" : "保存主题")
  }

  func saveCompositionTheme(
    draft: ThemeCompositionDraft,
    origin: ThemeEditorOrigin,
    apply: Bool
  ) async throws {
    let normalized = draft.normalized
    guard !normalized.name.isEmpty else {
      throw CocoaError(.validationMissingMandatoryProperty)
    }
    switch origin {
    case .create:
      break
    case .edit(let libraryID):
      try validateLibraryID(libraryID)
      guard libraryID.hasPrefix("custom-") else {
        throw CocoaError(.fileWriteNoPermission)
      }
    case .duplicate(let sourceLibraryID):
      try validateLibraryID(sourceLibraryID)
    }
    guard normalized.taskBackground.imageURL.isFileURL,
      fileManager.isReadableFile(atPath: normalized.taskBackground.imageURL.path)
    else {
      throw CocoaError(
        .fileReadNoSuchFile,
        userInfo: [NSFilePathErrorKey: normalized.taskBackground.imageURL.path]
      )
    }
    for layer in normalized.composition.layers where layer.type == .image {
      guard let asset = layer.asset, asset.hasPrefix("/"),
        fileManager.isReadableFile(atPath: asset)
      else {
        throw CocoaError(
          .fileReadNoSuchFile,
          userInfo: [NSFilePathErrorKey: layer.asset ?? ""]
        )
      }
    }

    let outputDirectoryURL = fileManager.temporaryDirectory
      .appendingPathComponent("paletide-composition-\(UUID().uuidString)", isDirectory: true)
    defer { try? fileManager.removeItem(at: outputDirectoryURL) }
    let renderTask = Task.detached(priority: .userInitiated) {
      try ThemeCompositionRenderer().render(
        draft: normalized,
        outputDirectoryURL: outputDirectoryURL,
        cancellationCheck: { try Task.checkCancellation() }
      )
    }
    let rendered = try await withTaskCancellationHandler {
      try await renderTask.value
    } onCancel: {
      renderTask.cancel()
    }
    let request = ThemeCompositionOptionsRequest(
      origin: origin,
      draft: normalized,
      rendered: rendered,
      apply: apply
    )
    let requestURL = outputDirectoryURL.appendingPathComponent("request.json")
    let data = try encoder.encode(request)
    try data.write(to: requestURL, options: [.atomic])
    try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: requestURL.path)

    let script: URL
    if apply {
      script = installedScript("load-image-theme-macos.sh")
    } else if let available = availableScript("load-image-theme-macos.sh") {
      script = available
    } else {
      throw CocoaError(.fileNoSuchFile)
    }
    let result = try await commandRunner.run(
      executableURL: URL(fileURLWithPath: "/bin/bash"),
      arguments: [script.path, "--options-json", requestURL.path],
      currentDirectoryURL: script.deletingLastPathComponent().deletingLastPathComponent(),
      timeoutSeconds: 180
    )
    try requireSuccess(result, operation: apply ? "保存并应用设计师主题" : "保存设计师主题")
  }

  func start() async throws {
    let script = installedScript("start-dream-skin-macos.sh")
    let result = try await commandRunner.run(
      executableURL: URL(fileURLWithPath: "/bin/bash"),
      arguments: [script.path, "--restart-existing"],
      currentDirectoryURL: installedEngineURL,
      timeoutSeconds: 110
    )
    try requireSuccess(result, operation: "启用主题")
  }

  func pause() async throws {
    guard let script = availableScript("pause-dream-skin-macos.sh") else {
      throw CocoaError(.fileNoSuchFile)
    }
    let result = try await commandRunner.run(
      executableURL: URL(fileURLWithPath: "/bin/bash"),
      arguments: [script.path],
      currentDirectoryURL: script.deletingLastPathComponent().deletingLastPathComponent(),
      timeoutSeconds: 30
    )
    try requireSuccess(result, operation: "暂停主题")
  }

  func restore(restartCodex: Bool) async throws {
    guard let script = availableScript("restore-dream-skin-macos.sh") else {
      throw CocoaError(.fileNoSuchFile)
    }
    var arguments = [script.path]
    if restartCodex { arguments.append("--restart-codex") }
    let result = try await commandRunner.run(
      executableURL: URL(fileURLWithPath: "/bin/bash"),
      // Current installs do not change Codex appearance settings. Removing the
      // live payload and reopening Codex normally is the lossless restore path.
      arguments: arguments,
      currentDirectoryURL: script.deletingLastPathComponent().deletingLastPathComponent(),
      timeoutSeconds: 60
    )
    try requireSuccess(result, operation: "恢复官方外观")
  }

  func doctor() async throws -> CommandOutput {
    guard let script = availableScript("doctor-macos.sh") else {
      throw CocoaError(.fileNoSuchFile)
    }
    return try await commandRunner.run(
      executableURL: URL(fileURLWithPath: "/bin/bash"),
      arguments: [script.path],
      currentDirectoryURL: script.deletingLastPathComponent().deletingLastPathComponent(),
      timeoutSeconds: 90
    )
  }

  func diagnosticReport(status current: EngineStatus) async -> String {
    let checkResult: String
    do {
      let output = try await doctor()
      if output.didTimeOut {
        checkResult = "超时"
      } else if output.exitCode == 0 {
        checkResult = "通过"
      } else {
        checkResult = "未通过（代码 \(output.exitCode)）"
      }
    } catch {
      checkResult = "未完成"
    }

    let officialApp = codexApplicationURL?.lastPathComponent ?? "未找到"
    let componentVersion = installedVersion.isEmpty ? "未安装" : installedVersion
    let selectedTheme = current.themeName.isEmpty ? "否" : "是"
    #if arch(arm64)
    let architecture = "arm64"
    #elseif arch(x86_64)
    let architecture = "x86_64"
    #else
    let architecture = "unknown"
    #endif
    return [
      "Paletide 诊断报告",
      "生成时间：\(ISO8601DateFormatter().string(from: Date()))",
      "应用版本：\(bundledVersion.isEmpty ? "未知" : bundledVersion)",
      "组件版本：\(componentVersion)",
      "macOS：\(ProcessInfo.processInfo.operatingSystemVersionString)",
      "架构：\(architecture)",
      "官方应用：\(officialApp)",
      "官方应用运行中：\(current.codexRunning ? "是" : "否")",
      "已选择主题：\(selectedTheme)",
      "主题会话：\(current.session)",
      "守护进程：\(current.injectorAlive ? "正常" : "未连接")",
      "本地端口：\(current.port)",
      "本地连接：\(current.cdpOk ? "正常" : "未连接")",
      "完整检查：\(checkResult)",
      "",
      "本报告不包含图片、密钥、Codex 配置、完整用户路径或原始进程命令。",
    ].joined(separator: "\n")
  }

  func cancelCurrentCommand() {
    commandRunner.cancelCurrent()
  }

  func deleteTheme(_ item: ThemeItem) throws {
    guard !item.isBuiltIn else { return }
    let resolvedRoot = themesURL.resolvingSymlinksInPath().standardizedFileURL
    let resolvedTheme = item.directoryURL.resolvingSymlinksInPath().standardizedFileURL
    guard resolvedTheme.deletingLastPathComponent() == resolvedRoot else {
      throw CocoaError(.fileWriteInvalidFileName)
    }
    try fileManager.removeItem(at: resolvedTheme)
  }

  private func installedScript(_ name: String) -> URL {
    installedEngineURL.appendingPathComponent("scripts/\(name)")
  }

  private func availableScript(_ name: String) -> URL? {
    let bundled = bundledEngineURL.appendingPathComponent("scripts/\(name)")
    if fileManager.isExecutableFile(atPath: bundled.path) { return bundled }
    let installed = installedScript(name)
    return fileManager.isExecutableFile(atPath: installed.path) ? installed : nil
  }

  private func readVersion(at root: URL) -> String? {
    guard let value = try? String(contentsOf: root.appendingPathComponent("VERSION"), encoding: .utf8)
    else { return nil }
    return value.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private func loadThemes(at root: URL) -> [ThemeItem] {
    let directories = (try? fileManager.contentsOfDirectory(
      at: root,
      includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
      options: [.skipsHiddenFiles]
    )) ?? []
    return directories.compactMap(loadTheme)
  }

  private func loadTheme(directoryURL: URL) -> ThemeItem? {
    let directoryValues = try? directoryURL.resourceValues(forKeys: [
      .isDirectoryKey,
      .isSymbolicLinkKey,
    ])
    guard directoryValues?.isDirectory == true, directoryValues?.isSymbolicLink != true else {
      return nil
    }
    let metadataURL = directoryURL.appendingPathComponent("theme.json")
    let metadataValues = try? metadataURL.resourceValues(forKeys: [
      .isRegularFileKey,
      .isSymbolicLinkKey,
    ])
    guard metadataValues?.isRegularFile == true, metadataValues?.isSymbolicLink != true,
      let data = try? Data(contentsOf: metadataURL),
      let metadata = try? decoder.decode(ThemeMetadata.self, from: data),
      [1, 2].contains(metadata.schemaVersion),
      (metadata.schemaVersion == 1 && metadata.kind == .standard
        || metadata.schemaVersion == 2 && metadata.kind == .composition),
      (metadata.schemaVersion == 1
        || metadata.variants != nil && metadata.components != nil && metadata.composition != nil),
      metadata.image == URL(fileURLWithPath: metadata.image).lastPathComponent,
      !metadata.image.isEmpty
    else { return nil }

    let resolvedDirectory = directoryURL.resolvingSymlinksInPath().standardizedFileURL
    func imageURL(named name: String, requireContentHash: Bool = false) -> URL? {
      guard !name.isEmpty, name == URL(fileURLWithPath: name).lastPathComponent,
        !requireContentHash || name.range(
          of: #"^art-[0-9a-f]{64}\.(?:png|jpg|jpeg|webp)$"#,
          options: .regularExpression
        ) != nil
      else { return nil }
      let candidate = directoryURL.appendingPathComponent(name).standardizedFileURL
      let values = try? candidate.resourceValues(forKeys: [
        .isRegularFileKey,
        .isSymbolicLinkKey,
      ])
      let resolved = candidate.resolvingSymlinksInPath().standardizedFileURL
      guard values?.isRegularFile == true,
        values?.isSymbolicLink != true,
        resolved.deletingLastPathComponent() == resolvedDirectory
      else { return nil }
      return resolved
    }

    if metadata.schemaVersion == 2 {
      guard let artworks = metadata.artworks,
        let homeHero = artworks.homeHero,
        let homeBackground = artworks.homeBackground,
        let taskBackground = artworks.taskBackground,
        let variants = metadata.variants,
        let composition = metadata.composition,
        metadata.image == homeBackground.image,
        variants.wide.artworks.homeHero.image == homeHero.image,
        variants.wide.artworks.homeBackground.image == homeBackground.image
      else { return nil }

      var imageNames = [
        metadata.image,
        homeHero.image,
        homeBackground.image,
        taskBackground.image,
        variants.wide.artworks.homeHero.image,
        variants.wide.artworks.homeBackground.image,
        variants.compact.artworks.homeHero.image,
        variants.compact.artworks.homeBackground.image,
      ]
      if let source = metadata.taskBackground { imageNames.append(source.image) }
      for variant in [variants.wide, variants.compact] {
        if let image = variant.artworks.suggestionCards?.image { imageNames.append(image) }
        if let image = variant.artworks.composer?.image { imageNames.append(image) }
        if let image = variant.artworks.sidebar?.image { imageNames.append(image) }
        if let image = variant.decorations?.homeHeaderBadge?.image { imageNames.append(image) }
        if let image = variant.decorations?.composerCornerDecal?.image { imageNames.append(image) }
      }
      for layer in composition.layers where layer.type == .image {
        guard let asset = layer.asset else { return nil }
        imageNames.append(asset)
      }
      guard imageNames.allSatisfy({ imageURL(named: $0, requireContentHash: true) != nil }) else {
        return nil
      }
    }
    guard let fallbackImageURL = imageURL(named: metadata.image) else { return nil }
    let backgroundArtwork = metadata.kind == .composition
      ? metadata.variants?.wide.artworks.homeBackground ?? metadata.artwork(for: .homeBackground)
      : metadata.artwork(for: .homeBackground)
    let backgroundImageURL = imageURL(named: backgroundArtwork.image)
    let previewImageURL = backgroundImageURL ?? fallbackImageURL
    let previewFocus = backgroundImageURL == nil
      ? ThemePreviewFocus(x: metadata.art?.focusX ?? 0.5, y: metadata.art?.focusY ?? 0.5)
      : ThemePreviewFocus(x: backgroundArtwork.focusX ?? 0.5, y: backgroundArtwork.focusY ?? 0.5)
    let resourceValues = try? metadataURL.resourceValues(forKeys: [.contentModificationDateKey])
    let modifiedAt = resourceValues?.contentModificationDate ?? .distantPast
    return ThemeItem(
      libraryID: directoryURL.lastPathComponent,
      metadata: metadata,
      directoryURL: directoryURL,
      imageURL: previewImageURL,
      previewFocus: previewFocus,
      previewZoom: backgroundArtwork.zoom ?? ThemeArtworkZoom.defaultValue,
      modifiedAt: modifiedAt
    )
  }

  private func validateLibraryID(_ id: String) throws {
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
    guard !id.isEmpty, id.count <= 80, id.unicodeScalars.allSatisfy(allowed.contains) else {
      throw CocoaError(.fileReadInvalidFileName)
    }
  }

  private func requireSuccess(_ result: CommandOutput, operation: String) throws {
    guard result.exitCode == 0 else { throw EngineCommandError(operation: operation, output: result) }
  }
}
