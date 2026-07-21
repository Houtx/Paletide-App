import Foundation

@main
struct ComponentSetupGateTests {
  static func main() {
    testSetupStates()
    testComponentIntegrity()
    print("PASS: theme actions require explicit component setup first.")
  }

  private static func testSetupStates() {
    let ready = ComponentSetupState(
      isInstalled: true,
      needsSetup: false,
      installedVersion: "1.6.5"
    )
    let install = ComponentSetupState(
      isInstalled: false,
      needsSetup: true,
      installedVersion: ""
    )
    let repair = ComponentSetupState(
      isInstalled: false,
      needsSetup: true,
      installedVersion: "1.5.1"
    )
    let update = ComponentSetupState(
      isInstalled: true,
      needsSetup: true,
      installedVersion: "1.5.1"
    )

    precondition(ready == .ready && !ready.blocksThemeApplication)
    precondition(install == .install && install.blocksThemeApplication)
    precondition(repair == .repair && repair.blocksThemeApplication)
    precondition(update == .update && update.blocksThemeApplication)
    precondition(install.actionTitle == "安装组件")
    precondition(repair.actionTitle == "修复组件")
    precondition(update.actionTitle == "更新组件")
    precondition(install.promptTitle == "请先安装主题组件")
    precondition(repair.promptTitle == "请先修复主题组件")
    precondition(update.promptTitle == "请先更新主题组件")
    precondition(install.bannerMessage.contains("安装"))
    precondition(repair.bannerMessage.contains("修复"))
    precondition(update.bannerMessage.contains("更新"))
    precondition([install, repair, update].allSatisfy {
      $0.promptMessage.contains("完成后") && $0.promptMessage.contains("再次执行")
    })

    let actionableNotice = UserNotice(
      kind: .information,
      title: update.promptTitle,
      message: update.promptMessage,
      action: .installComponents
    )
    precondition(actionableNotice.action == .installComponents)
  }

  private static func testComponentIntegrity() {
    let fileManager = FileManager.default
    let root = fileManager.temporaryDirectory
      .appendingPathComponent("paletide-component-gate-\(UUID().uuidString)", isDirectory: true)
    defer { try? fileManager.removeItem(at: root) }

    for name in EngineController.requiredExecutableScripts {
      let url = root.appendingPathComponent("scripts/\(name)")
      try! fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      precondition(fileManager.createFile(atPath: url.path, contents: Data("#!/bin/bash\n".utf8)))
      try! fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
    }
    for path in EngineController.requiredComponentFiles {
      let url = root.appendingPathComponent(path)
      try! fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      if !fileManager.fileExists(atPath: url.path) {
        precondition(fileManager.createFile(atPath: url.path, contents: Data()))
      }
    }

    precondition(EngineController.isCompleteComponentInstallation(at: root))
    let matchingRoot = root.appendingPathComponent("matching", isDirectory: true)
    let componentPaths = Set(
      EngineController.requiredComponentFiles
        + EngineController.requiredExecutableScripts.map { "scripts/\($0)" }
    )
    for path in componentPaths {
      let source = root.appendingPathComponent(path)
      let destination = matchingRoot.appendingPathComponent(path)
      try! fileManager.createDirectory(
        at: destination.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      try! fileManager.copyItem(at: source, to: destination)
    }
    precondition(EngineController.componentInstallationMatches(
      bundledRoot: root,
      installedRoot: matchingRoot
    ))
    try! Data("changed\n".utf8).write(
      to: matchingRoot.appendingPathComponent("scripts/theme-transaction.mjs")
    )
    precondition(!EngineController.componentInstallationMatches(
      bundledRoot: root,
      installedRoot: matchingRoot
    ))

    let themeDependencies = [
      "scripts/image-metadata.mjs",
      "scripts/stage-theme.mjs",
      "scripts/theme-config.mjs",
      "scripts/theme-schema.mjs",
      "scripts/theme-transaction.mjs",
      "scripts/write-theme.mjs",
    ]
    precondition(Set(themeDependencies).isSubset(of: Set(EngineController.requiredComponentFiles)))
    for path in themeDependencies {
      let url = root.appendingPathComponent(path)
      try! fileManager.removeItem(at: url)
      precondition(!EngineController.isCompleteComponentInstallation(at: root))
      precondition(fileManager.createFile(atPath: url.path, contents: Data()))
    }
  }
}
