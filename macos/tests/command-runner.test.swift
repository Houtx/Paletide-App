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

    print("PASS: command cancellation and hard timeout stop child processes promptly.")
  }
}
