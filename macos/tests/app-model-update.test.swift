import Foundation

private struct TestUpdateFailure: LocalizedError {
  var errorDescription: String? { "测试网络不可用" }
}

private final class SequencedUpdateChecker: AppUpdateChecking, @unchecked Sendable {
  enum Action {
    case result(AppUpdateResult)
    case failure(Error)
  }

  let currentVersion: String
  let downloadURL = UpdateController.stableDownloadURL
  var actions: [Action]
  private(set) var checkCount = 0

  init(currentVersion: String, actions: [Action]) {
    self.currentVersion = currentVersion
    self.actions = actions
  }

  func check() async throws -> AppUpdateResult {
    checkCount += 1
    guard !actions.isEmpty else { throw TestUpdateFailure() }
    switch actions.removeFirst() {
    case .result(let result): return result
    case .failure(let error): throw error
    }
  }
}

private actor CheckCounter {
  private var count = 0
  func increment() { count += 1 }
  func value() -> Int { count }
}

private struct SlowUpdateChecker: AppUpdateChecking {
  let currentVersion = "1.8.0"
  let downloadURL = UpdateController.stableDownloadURL
  let counter: CheckCounter

  func check() async throws -> AppUpdateResult {
    await counter.increment()
    try await Task.sleep(nanoseconds: 150_000_000)
    return AppUpdateResult(
      currentVersion: currentVersion,
      latestVersion: "1.8.1",
      isUpdateAvailable: true,
      checkedAt: Date(timeIntervalSince1970: 3)
    )
  }
}

@main
struct AppModelUpdateTests {
  @MainActor
  static func main() async {
    testOfficialWebsiteContract()
    await testStateTransitionsStayNonBlocking()
    await testConcurrentChecksAreDeduplicated()
    print("PASS: app website and update state contracts are valid.")
  }

  @MainActor
  private static func testOfficialWebsiteContract() {
    let url = AppModel.officialWebsiteURL
    precondition(url.absoluteString == "https://paletide.haoyunqiankun.com/")
    precondition(url.scheme == "https")
    precondition(url.host == "paletide.haoyunqiankun.com")
    precondition(url.path == "/")
    precondition(url.query == nil)
    precondition(url.fragment == nil)
  }

  @MainActor
  private static func testStateTransitionsStayNonBlocking() async {
    let first = AppUpdateResult(
      currentVersion: "1.8.0",
      latestVersion: "1.9.0",
      isUpdateAvailable: true,
      checkedAt: Date(timeIntervalSince1970: 1)
    )
    let second = AppUpdateResult(
      currentVersion: "1.8.0",
      latestVersion: "2.0.0",
      isUpdateAvailable: true,
      checkedAt: Date(timeIntervalSince1970: 2)
    )
    let checker = SequencedUpdateChecker(
      currentVersion: "1.8.0",
      actions: [
        .result(first),
        .failure(TestUpdateFailure()),
        .result(second),
        .result(second),
      ]
    )
    let model = AppModel(updateController: checker, startsMonitoring: false)

    precondition(model.updateState.phase == .idle)
    precondition(!model.isBusy)
    precondition(model.notice == nil)

    await model.checkForUpdates(manual: false)
    precondition(model.updateState.phase == .completed)
    precondition(model.updateState.latestVersion == "1.9.0")
    precondition(model.shouldShowUpdateBanner)
    precondition(model.toast == nil)
    precondition(!model.isBusy)

    model.dismissUpdateBanner()
    precondition(!model.shouldShowUpdateBanner)
    await model.checkForUpdates(manual: false)
    precondition(model.updateState.phase == .failed)
    precondition(model.updateState.latestVersion == "1.9.0")
    precondition(model.updateState.isUpdateAvailable)
    precondition(model.updateState.message == "测试网络不可用")
    precondition(!model.shouldShowUpdateBanner)
    precondition(model.notice == nil)
    precondition(!model.isBusy)

    await model.checkForUpdates(manual: false)
    precondition(model.updateState.latestVersion == "2.0.0")
    precondition(model.shouldShowUpdateBanner)
    precondition(model.toast == nil)

    model.dismissUpdateBanner()
    await model.checkForUpdates(manual: true)
    precondition(model.shouldShowUpdateBanner)
    precondition(model.toast == "发现 Paletide v2.0.0")
    precondition(checker.checkCount == 4)
    precondition(!model.isBusy)
  }

  @MainActor
  private static func testConcurrentChecksAreDeduplicated() async {
    let counter = CheckCounter()
    let model = AppModel(
      updateController: SlowUpdateChecker(counter: counter),
      startsMonitoring: false
    )
    let firstCheck = Task { await model.checkForUpdates(manual: false) }

    while await counter.value() == 0 {
      await Task.yield()
    }
    precondition(model.isCheckingForUpdates)
    await model.checkForUpdates(manual: true)
    let countDuringCheck = await counter.value()
    precondition(countDuringCheck == 1)
    await firstCheck.value

    let finalCount = await counter.value()
    precondition(finalCount == 1)
    precondition(model.updateState.phase == .completed)
    precondition(model.shouldShowUpdateBanner)
    precondition(!model.isBusy)
  }
}
