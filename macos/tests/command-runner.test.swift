import Foundation

@main
struct CommandRunnerTest {
  static func main() async throws {
    let runner = CommandRunner()
    let cancelStartedAt = Date()
    let cancellable = Task {
      try await runner.run(
        executableURL: URL(fileURLWithPath: "/bin/bash"),
        arguments: ["-c", "trap '' TERM; /bin/sleep 30 & wait"],
        timeoutSeconds: 30
      )
    }
    try await Task.sleep(nanoseconds: 300_000_000)
    runner.cancelCurrent()
    let cancelled = try await cancellable.value
    precondition(cancelled.exitCode != 0, "A cancelled command must not report success.")
    precondition(Date().timeIntervalSince(cancelStartedAt) < 5, "Cancellation must stop the process tree promptly.")

    let timeoutStartedAt = Date()
    let timedOut = try await runner.run(
      executableURL: URL(fileURLWithPath: "/bin/bash"),
      arguments: ["-c", "/bin/sleep 30 & wait"],
      timeoutSeconds: 0.2
    )
    precondition(timedOut.didTimeOut, "The hard timeout must be observable by the caller.")
    precondition(timedOut.exitCode == 124, "A timed-out command must use exit code 124.")
    precondition(Date().timeIntervalSince(timeoutStartedAt) < 5, "Timeout must stop the process tree promptly.")

    let fileManager = FileManager.default
    let root = fileManager.temporaryDirectory
      .appendingPathComponent("paletide-recovery-fallback-\(UUID().uuidString)", isDirectory: true)
    defer { try? fileManager.removeItem(at: root) }
    let bundledEngine = root.appendingPathComponent("bundled", isDirectory: true)
    let missingInstalledEngine = root.appendingPathComponent("missing-installed", isDirectory: true)
    let stateRoot = root.appendingPathComponent("state", isDirectory: true)
    let pauseScript = bundledEngine.appendingPathComponent("scripts/pause-dream-skin-macos.sh")
    try fileManager.createDirectory(
      at: pauseScript.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )
    try Data("#!/bin/bash\nset -e\npwd > pause-cwd.txt\n".utf8).write(to: pauseScript)
    try fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: pauseScript.path)

    let recoveryEngine = EngineController(
      bundledEngineURL: bundledEngine,
      installedEngineURL: missingInstalledEngine,
      stateRootURL: stateRoot
    )
    try await recoveryEngine.pause()
    let pauseWorkingDirectory = try String(
      contentsOf: bundledEngine.appendingPathComponent("pause-cwd.txt"),
      encoding: .utf8
    ).trimmingCharacters(in: .whitespacesAndNewlines)
    precondition(
      URL(fileURLWithPath: pauseWorkingDirectory).standardizedFileURL == bundledEngine.standardizedFileURL,
      "Bundled recovery scripts must run from their own engine root."
    )

    print("PASS: command cancellation, timeout, and bundled recovery fallback are safe.")
  }
}
