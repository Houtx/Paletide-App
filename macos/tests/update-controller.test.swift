import Foundation

private final class TestUpdateTransport: UpdateTransport, @unchecked Sendable {
  enum Action {
    case response(UpdateHTTPResponse)
    case failure(Error)
  }

  var actions: [Action]
  var requestedURLs: [URL] = []
  var requestedHeaders: [[String: String]] = []
  var requestedTimeouts: [TimeInterval] = []
  var requestedLimits: [Int] = []

  init(_ actions: [Action]) {
    self.actions = actions
  }

  func send(
    url: URL,
    headers: [String: String],
    timeout: TimeInterval,
    maximumResponseBytes: Int
  ) async throws -> UpdateHTTPResponse {
    requestedURLs.append(url)
    requestedHeaders.append(headers)
    requestedTimeouts.append(timeout)
    requestedLimits.append(maximumResponseBytes)
    guard !actions.isEmpty else { throw UpdateTransportError.connectivity }
    switch actions.removeFirst() {
    case .response(let response): return response
    case .failure(let error): throw error
    }
  }
}

private struct TestUpdateClock: UpdateClock {
  let value: Date
  func now() -> Date { value }
}

private func releaseData(
  tag: String,
  assetNames: [String] = [UpdateController.releaseAssetName],
  draft: Bool = false,
  prerelease: Bool = false,
  assetState: String = "uploaded",
  assetSize: Int = 1_024
) -> Data {
  let assets: [[String: Any]] = assetNames.map { name in
    [
      "name": name,
      "state": assetState,
      "size": assetSize,
      "browser_download_url": "https://attacker.invalid/\(name)",
    ]
  }
  return try! JSONSerialization.data(withJSONObject: [
    "tag_name": tag,
    "draft": draft,
    "prerelease": prerelease,
    "assets": assets,
  ])
}

private func response(_ data: Data, status: Int = 200) -> UpdateHTTPResponse {
  UpdateHTTPResponse(statusCode: status, data: data)
}

private func expectError(
  _ expected: AppUpdateCheckError,
  operation: () async throws -> Void
) async {
  do {
    try await operation()
    preconditionFailure("Expected update check to fail with \(expected).")
  } catch let error as AppUpdateCheckError {
    precondition(error == expected, "Expected \(expected), got \(error).")
  } catch {
    preconditionFailure("Expected AppUpdateCheckError, got \(error).")
  }
}

@main
struct UpdateControllerTests {
  static func main() async {
    testSemanticVersions()
    testTrustedReleaseChannel()
    await testNewerVersionAndFixedDownloadURL()
    await testSameAndOlderReleasesAreUpToDate()
    await testInvalidTagsAndMissingDMG()
    await testMalformedOversizedAndHTTPResponses()
    print("PASS: Paletide update checks use trusted releases and semantic versions.")
  }

  private static func testSemanticVersions() {
    precondition(AppVersion("1.7.9")! < AppVersion("1.8.0")!)
    precondition(AppVersion("1.10.0")! > AppVersion("1.9.9")!)
    precondition(AppVersion("v2.1.0")! == AppVersion("2.1.0")!)

    for invalid in [
      "", "v", "1", "1.2", "1.2.3.4", "V1.2.3", "1.02.3", "1.-2.3",
      "1.2.beta", "v1.2.3-beta", " v1.2.3", "v1.2.3 ",
    ] {
      precondition(AppVersion(invalid) == nil, "Unexpectedly accepted version: \(invalid)")
    }
  }

  private static func testTrustedReleaseChannel() {
    precondition(UpdateController.isTrustedReleaseAPIURL(UpdateController.latestReleaseAPIURL))
    precondition(UpdateController.isTrustedDownloadURL(UpdateController.stableDownloadURL))
    precondition(!UpdateController.isTrustedReleaseAPIURL(
      URL(string: "https://api.github.com.evil.invalid/repos/Houtx/Paletide-App-Public-Release/releases/latest")!
    ))
    precondition(!UpdateController.isTrustedDownloadURL(
      URL(string: "https://github.com/Houtx/Other/releases/latest/download/paletide-macos.dmg")!
    ))
  }

  private static func testNewerVersionAndFixedDownloadURL() async {
    let checkedAt = ISO8601DateFormatter().date(from: "2026-07-20T12:00:00Z")!
    let transport = TestUpdateTransport([
      .response(response(releaseData(tag: "v1.8.0"))),
    ])
    let subject = UpdateController(
      currentVersion: "1.7.1",
      transport: transport,
      clock: TestUpdateClock(value: checkedAt)
    )
    let result = try! await subject.check()

    precondition(result.currentVersion == "1.7.1")
    precondition(result.latestVersion == "1.8.0")
    precondition(result.isUpdateAvailable)
    precondition(result.checkedAt == checkedAt)
    precondition(subject.downloadURL == UpdateController.stableDownloadURL)
    precondition(subject.downloadURL.absoluteString ==
      "https://github.com/Houtx/Paletide-App-Public-Release/releases/latest/download/paletide-macos.dmg")
    precondition(transport.requestedURLs == [UpdateController.latestReleaseAPIURL])
    precondition(transport.requestedHeaders.first?["Accept"] == "application/vnd.github+json")
    precondition(transport.requestedHeaders.first?["User-Agent"] == "Paletide/1.7.1")
    precondition(transport.requestedTimeouts.first == 12)
    precondition(transport.requestedLimits.first == UpdateController.maximumResponseBytes)
  }

  private static func testSameAndOlderReleasesAreUpToDate() async {
    for (current, latest) in [("1.8.0", "v1.8.0"), ("1.10.0", "v1.9.9")] {
      let transport = TestUpdateTransport([
        .response(response(releaseData(tag: latest))),
      ])
      let result = try! await UpdateController(
        currentVersion: current,
        transport: transport,
        clock: TestUpdateClock(value: Date(timeIntervalSince1970: 0))
      ).check()
      precondition(!result.isUpdateAvailable)
    }
  }

  private static func testInvalidTagsAndMissingDMG() async {
    let invalidTag = TestUpdateTransport([
      .response(response(releaseData(tag: "latest"))),
    ])
    await expectError(.invalidTag) {
      _ = try await UpdateController(currentVersion: "1.8.0", transport: invalidTag).check()
    }

    let missingAsset = TestUpdateTransport([
      .response(response(releaseData(tag: "v1.8.1", assetNames: ["other.dmg"]))),
    ])
    await expectError(.missingDMG) {
      _ = try await UpdateController(currentVersion: "1.8.0", transport: missingAsset).check()
    }

    let draft = TestUpdateTransport([
      .response(response(releaseData(tag: "v1.8.1", draft: true))),
    ])
    await expectError(.unavailableRelease) {
      _ = try await UpdateController(currentVersion: "1.8.0", transport: draft).check()
    }

    for unavailableAsset in [
      releaseData(tag: "v1.8.1", assetState: "new"),
      releaseData(tag: "v1.8.1", assetSize: 0),
    ] {
      let transport = TestUpdateTransport([.response(response(unavailableAsset))])
      await expectError(.missingDMG) {
        _ = try await UpdateController(currentVersion: "1.8.0", transport: transport).check()
      }
    }
  }

  private static func testMalformedOversizedAndHTTPResponses() async {
    let malformed = TestUpdateTransport([
      .response(response(Data("not json".utf8))),
    ])
    await expectError(.invalidResponse) {
      _ = try await UpdateController(currentVersion: "1.8.0", transport: malformed).check()
    }

    let oversized = TestUpdateTransport([
      .response(response(Data(repeating: 0x20, count: UpdateController.maximumResponseBytes + 1))),
    ])
    await expectError(.responseTooLarge) {
      _ = try await UpdateController(currentVersion: "1.8.0", transport: oversized).check()
    }

    let unavailable = TestUpdateTransport([
      .response(response(Data(), status: 503)),
    ])
    await expectError(.httpStatus(503)) {
      _ = try await UpdateController(currentVersion: "1.8.0", transport: unavailable).check()
    }

    let invalidCurrent = TestUpdateTransport([])
    await expectError(.invalidCurrentVersion) {
      _ = try await UpdateController(currentVersion: "development", transport: invalidCurrent).check()
    }
    precondition(invalidCurrent.requestedURLs.isEmpty)
  }
}
