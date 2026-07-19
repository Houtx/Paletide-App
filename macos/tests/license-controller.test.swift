import CryptoKit
import Foundation

private let testKey = "PALE-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD"
private let platformUUID = "11111111-2222-3333-8444-555555555555"
private let otherPlatformUUID = "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee"
private let fixedNonce = "nonce-for-paletide-tests"
private let baseDate = ISO8601DateFormatter().date(from: "2026-07-19T00:00:10Z")!

private final class TestStorage: LicenseStorage, @unchecked Sendable {
  let leaseFileURL: URL
  var key: String?
  var installationID: String?
  var envelope: Data?
  var failLeaseSave = false
  var failKeyLoad = false
  var failLeaseDelete = false
  var failKeyDelete = false
  var failInstallationSave = false
  var keyLoadCount = 0

  init(root: URL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)) {
    leaseFileURL = root.appendingPathComponent(LicenseController.leaseFileName)
  }

  func loadLicenseKey() throws -> String? {
    keyLoadCount += 1
    if failKeyLoad { throw TestFailure() }
    return key
  }
  func saveLicenseKey(_ key: String) throws { self.key = key }
  func deleteLicenseKey() throws {
    if failKeyDelete { throw TestFailure() }
    key = nil
  }
  func loadInstallationID() throws -> String? { installationID }
  func saveInstallationID(_ installationID: String) throws {
    if failInstallationSave { throw TestFailure() }
    self.installationID = installationID
  }
  func loadLeaseEnvelope() throws -> Data? { envelope }
  func saveLeaseEnvelope(_ envelope: Data) throws {
    if failLeaseSave { throw TestFailure() }
    self.envelope = envelope
  }
  func deleteLeaseEnvelope() throws {
    if failLeaseDelete { throw TestFailure() }
    envelope = nil
  }
}

private final class TestTransport: LicenseTransport, @unchecked Sendable {
  enum Action {
    case response(LicenseHTTPResponse)
    case failure(Error)
  }

  var actions: [Action] = []
  var requestBodies: [Data] = []

  func send(
    url _: URL,
    body: Data,
    headers _: [String: String],
    timeout _: TimeInterval,
    maximumResponseBytes _: Int
  ) async throws -> LicenseHTTPResponse {
    requestBodies.append(body)
    guard !actions.isEmpty else { throw LicenseTransportError.connectivity("offline") }
    switch actions.removeFirst() {
    case .response(let response): return response
    case .failure(let error): throw error
    }
  }
}

private final class TestClock: LicenseClock, @unchecked Sendable {
  var value: Date
  init(_ value: Date) { self.value = value }
  func now() -> Date { value }
}

private struct TestDevice: LicenseDeviceProviding {
  let value: String?
  func platformUUID() -> String? { value }
}

private struct TestNonce: LicenseNonceProviding {
  let value: String
  func nonce() -> String { value }
}

private struct TestFailure: Error { }

private func configuration(
  publicKey: Data,
  root: URL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
  maximumResponseBytes: Int = 64 * 1024,
  offlineGrace: TimeInterval = LicensePolicy.offlineGrace
) -> LicenseConfiguration {
  LicenseConfiguration(
    productID: "paletide",
    endpoint: URL(string: "https://license.example.test/v1/check")!,
    appVersion: "test",
    publicKey: publicKey,
    stateRoot: root,
    requestTimeout: 1,
    maximumResponseBytes: maximumResponseBytes,
    offlineGrace: offlineGrace,
    allowedClockSkew: 300,
    maximumLeaseDuration: 86_400
  )
}

private func timestamp(_ offset: TimeInterval) -> String {
  let formatter = ISO8601DateFormatter()
  formatter.formatOptions = [.withInternetDateTime]
  return formatter.string(from: baseDate.addingTimeInterval(offset))
}

private func payload(
  installationID: String,
  nonce: String = fixedNonce,
  productID: String = "paletide",
  status: String = "active",
  message: String = "授权有效",
  customer: String = "测试用户",
  expiresOffset: TimeInterval? = nil,
  issuedOffset: TimeInterval = -10,
  validOffset: TimeInterval = 890
) -> LicensePayload {
  let expiresText = expiresOffset.map(timestamp) ?? ""
  return LicensePayload(
    schemaVersion: 1,
    productID: productID,
    installationID: installationID,
    nonce: nonce,
    status: status,
    message: message,
    customer: customer,
    licenseExpiresAtText: expiresText,
    issuedAtText: timestamp(issuedOffset),
    validUntilText: timestamp(validOffset),
    licenseExpiresAt: expiresOffset.map { baseDate.addingTimeInterval($0) },
    issuedAt: baseDate.addingTimeInterval(issuedOffset),
    validUntil: baseDate.addingTimeInterval(validOffset)
  )
}

private func envelope(_ payload: LicensePayload, privateKey: Curve25519.Signing.PrivateKey) -> Data {
  let signature = try! privateKey.signature(for: LicenseCanonicalJSON.encode(payload))
  let object: [String: Any] = [
    "payload": [
      "schema_version": payload.schemaVersion,
      "product_id": payload.productID,
      "installation_id": payload.installationID,
      "nonce": payload.nonce,
      "status": payload.status,
      "message": payload.message,
      "customer": payload.customer,
      "license_expires_at": payload.licenseExpiresAtText,
      "issued_at": payload.issuedAtText,
      "valid_until": payload.validUntilText,
    ],
    "signature": signature.base64EncodedString(),
  ]
  return try! JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
}

private func controller(
  privateKey: Curve25519.Signing.PrivateKey,
  storage: TestStorage,
  transport: TestTransport,
  clock: TestClock,
  device: String? = platformUUID,
  maximumResponseBytes: Int = 64 * 1024,
  offlineGrace: TimeInterval = LicensePolicy.offlineGrace
) -> LicenseController {
  LicenseController(
    configuration: configuration(
      publicKey: privateKey.publicKey.rawRepresentation,
      maximumResponseBytes: maximumResponseBytes,
      offlineGrace: offlineGrace
    ),
    storage: storage,
    transport: transport,
    clock: clock,
    deviceProvider: TestDevice(value: device),
    nonceProvider: TestNonce(value: fixedNonce)
  )
}

private func response(_ data: Data, status: Int = 200) -> LicenseHTTPResponse {
  LicenseHTTPResponse(statusCode: status, data: data)
}

@main
struct LicenseControllerTests {
  static func main() async {
    precondition(LicensePolicy.backgroundRefreshInterval == 15 * 60)
    precondition(LicensePolicy.offlineGrace == 48 * 60 * 60)
    await testInitialKeychainReadIsLazy()
    await testOfflineDeadlineUsesEarlierLicenseExpiry()
    await testCustomOfflineGraceControlsStateAndColdStart()
    testCanonicalEd25519()
    testProductionPublicKeyMatchesPEM()
    await testActivationAndCachePrivacy()
    await testTamperingAndFieldMismatches()
    await testSignedStatuses()
    await testOfflineGraceAndHTTPClassification()
    await testResponseLimitsAndFailClosedRules()
    await testLeaseWriteFailureDeletesOldCache()
    await testKeyStorageFailureIsReported()
    await testClearFailureCanRetry()
    await testFallbackIdentityMustPersist()
    await testStableInstallationIdentity()
    testPrivateAtomicFile()
    print("PASS: Paletide license signatures, leases, storage, and device identity are enforced.")
  }

  private static func testInitialKeychainReadIsLazy() async {
    let privateKey = Curve25519.Signing.PrivateKey()
    let storage = TestStorage()
    let subject = controller(
      privateKey: privateKey,
      storage: storage,
      transport: TestTransport(),
      clock: TestClock(baseDate)
    )
    precondition(storage.keyLoadCount == 0)
    _ = await subject.currentState()
    precondition(storage.keyLoadCount == 1)
    _ = await subject.currentState()
    precondition(storage.keyLoadCount == 1)
  }

  private static func testOfflineDeadlineUsesEarlierLicenseExpiry() async {
    let privateKey = Curve25519.Signing.PrivateKey()
    let storage = TestStorage()
    let transport = TestTransport()
    let installationID = LicenseController.derivedInstallationID(from: platformUUID)
    let licenseExpiry = baseDate.addingTimeInterval(60 * 60)
    let signed = envelope(
      payload(installationID: installationID, expiresOffset: 60 * 60),
      privateKey: privateKey
    )
    transport.actions = [.response(response(signed))]
    let subject = controller(
      privateKey: privateKey,
      storage: storage,
      transport: transport,
      clock: TestClock(baseDate)
    )
    let state = await subject.activate(testKey)
    precondition(state.offlineAvailableUntil == licenseExpiry)
  }

  private static func testCustomOfflineGraceControlsStateAndColdStart() async {
    let privateKey = Curve25519.Signing.PrivateKey()
    let storage = TestStorage()
    let transport = TestTransport()
    let clock = TestClock(baseDate)
    let customGrace: TimeInterval = 2 * 60 * 60
    let expectedDeadline = baseDate.addingTimeInterval(customGrace - 10)
    let installationID = LicenseController.derivedInstallationID(from: platformUUID)
    let signed = envelope(payload(installationID: installationID), privateKey: privateKey)
    transport.actions = [.response(response(signed))]
    let subject = controller(
      privateKey: privateKey,
      storage: storage,
      transport: transport,
      clock: clock,
      offlineGrace: customGrace
    )
    let activated = await subject.activate(testKey)
    precondition(activated.authorized)
    precondition(activated.offlineAvailableUntil == expectedDeadline)

    clock.value = expectedDeadline
    let coldOffline = controller(
      privateKey: privateKey,
      storage: storage,
      transport: TestTransport(),
      clock: clock,
      offlineGrace: customGrace
    )
    let coldOfflineState = await coldOffline.currentState()
    precondition(coldOfflineState.status == .offlineGrace && coldOfflineState.authorized)
    precondition(coldOfflineState.offlineAvailableUntil == expectedDeadline)

    clock.value = expectedDeadline.addingTimeInterval(1)
    let coldExpired = controller(
      privateKey: privateKey,
      storage: storage,
      transport: TestTransport(),
      clock: clock,
      offlineGrace: customGrace
    )
    let coldExpiredState = await coldExpired.currentState()
    precondition(coldExpiredState.status == .verificationRequired)
    precondition(!coldExpiredState.authorized)
    precondition(coldExpiredState.offlineAvailableUntil == expectedDeadline)
  }

  private static func testCanonicalEd25519() {
    let privateKey = Curve25519.Signing.PrivateKey()
    let installationID = LicenseController.derivedInstallationID(from: platformUUID)
    let value = payload(installationID: installationID)
    let canonical = String(data: LicenseCanonicalJSON.encode(value), encoding: .utf8)!
    let expected = "{\"customer\":\"测试用户\",\"installation_id\":\"" + installationID
      + "\",\"issued_at\":\"2026-07-19T00:00:00Z\",\"license_expires_at\":\"\",\"message\":\"授权有效\",\"nonce\":\"nonce-for-paletide-tests\",\"product_id\":\"paletide\",\"schema_version\":1,\"status\":\"active\",\"valid_until\":\"2026-07-19T00:15:00Z\"}"
    precondition(canonical == expected)
    let signature = try! privateKey.signature(for: Data(canonical.utf8))
    precondition(privateKey.publicKey.isValidSignature(signature, for: LicenseCanonicalJSON.encode(value)))
    var tampered = Data(canonical.utf8)
    tampered.append(0x20)
    precondition(!privateKey.publicKey.isValidSignature(signature, for: tampered))
  }

  private static func testProductionPublicKeyMatchesPEM() {
    let macOSRoot = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
    let pem = try! String(
      contentsOf: macOSRoot.appendingPathComponent("assets/license-public-key.pem"),
      encoding: .utf8
    )
    let spki = Data(base64Encoded: pem
      .split(whereSeparator: \.isNewline)
      .filter { !$0.hasPrefix("-----") }
      .joined())!
    precondition(spki.count == 44)
    precondition(Data(spki.suffix(32)) == LicenseConfiguration.production().publicKey)
  }

  private static func testActivationAndCachePrivacy() async {
    let privateKey = Curve25519.Signing.PrivateKey()
    let storage = TestStorage()
    let transport = TestTransport()
    let clock = TestClock(baseDate)
    let installationID = LicenseController.derivedInstallationID(from: platformUUID)
    let signed = envelope(payload(installationID: installationID), privateKey: privateKey)
    transport.actions = [.response(response(signed))]
    let subject = controller(
      privateKey: privateKey, storage: storage, transport: transport, clock: clock
    )
    let state = await subject.activate(testKey.lowercased())
    precondition(state.status == .active && state.authorized)
    precondition(state.installationID == installationID)
    precondition(state.maskedKey == "PALE-****-****-****-DDDDDDDD")
    precondition(
      state.offlineAvailableUntil
        == baseDate.addingTimeInterval(LicensePolicy.offlineGrace - 10)
    )
    precondition(!state.maskedKey.contains("AAAAAAAA"))
    precondition(storage.key == testKey)
    precondition(storage.envelope == signed)
    precondition(!String(data: storage.envelope!, encoding: .utf8)!.contains(testKey))
    let request = try! JSONSerialization.jsonObject(with: transport.requestBodies[0]) as! [String: Any]
    precondition(request["installation_id"] as? String == installationID)
    precondition(request["product_id"] as? String == "paletide")
    precondition(request["nonce"] as? String == fixedNonce)

    let unicodeStorage = TestStorage()
    let unicodeTransport = TestTransport()
    let unicodeCustomer = String(repeating: "客", count: 200)
    unicodeTransport.actions = [.response(response(envelope(
      payload(installationID: installationID, customer: unicodeCustomer),
      privateKey: privateKey
    )))]
    let unicodeSubject = controller(
      privateKey: privateKey,
      storage: unicodeStorage,
      transport: unicodeTransport,
      clock: TestClock(baseDate)
    )
    let unicodeActivation = await unicodeSubject.activate(testKey)
    precondition(unicodeActivation.authorized)
  }

  private static func testTamperingAndFieldMismatches() async {
    let privateKey = Curve25519.Signing.PrivateKey()
    let installationID = LicenseController.derivedInstallationID(from: platformUUID)
    let valid = envelope(payload(installationID: installationID), privateKey: privateKey)
    var object = try! JSONSerialization.jsonObject(with: valid) as! [String: Any]
    var body = object["payload"] as! [String: Any]
    body["message"] = "已篡改"
    object["payload"] = body
    let tampered = try! JSONSerialization.data(withJSONObject: object)

    let variants = [
      tampered,
      envelope(payload(installationID: installationID, productID: "other"), privateKey: privateKey),
      envelope(payload(installationID: UUID().uuidString.lowercased()), privateKey: privateKey),
      envelope(payload(installationID: installationID, nonce: "different-nonce"), privateKey: privateKey),
    ]
    for candidate in variants {
      let storage = TestStorage()
      let transport = TestTransport()
      transport.actions = [.response(response(candidate))]
      let subject = controller(
        privateKey: privateKey,
        storage: storage,
        transport: transport,
        clock: TestClock(baseDate)
      )
      let state = await subject.activate(testKey)
      precondition(!state.authorized && state.status == .invalidResponse)
      precondition(state.maskedKey.isEmpty)
      precondition(storage.key == nil && storage.envelope == nil)
    }
  }

  private static func testSignedStatuses() async {
    let cases: [(String, LicenseStatus)] = [
      ("revoked", .revoked),
      ("expired", .expired),
      ("invalid", .invalid),
      ("device_limit", .deviceLimit),
    ]
    for (serverStatus, expected) in cases {
      let privateKey = Curve25519.Signing.PrivateKey()
      let storage = TestStorage()
      let transport = TestTransport()
      let installationID = LicenseController.derivedInstallationID(from: platformUUID)
      transport.actions = [
        .response(response(envelope(payload(installationID: installationID), privateKey: privateKey))),
        .response(response(envelope(
          payload(installationID: installationID, status: serverStatus, message: "服务器状态"),
          privateKey: privateKey
        ))),
      ]
      let subject = controller(
        privateKey: privateKey,
        storage: storage,
        transport: transport,
        clock: TestClock(baseDate)
      )
      let activated = await subject.activate(testKey)
      precondition(activated.authorized)
      let state = await subject.refresh()
      precondition(state.status == expected && !state.authorized)
      precondition(storage.envelope != nil)
    }

    let privateKey = Curve25519.Signing.PrivateKey()
    let storage = TestStorage()
    let transport = TestTransport()
    let installationID = LicenseController.derivedInstallationID(from: platformUUID)
    transport.actions = [.response(response(envelope(
      payload(installationID: installationID, status: "device_limit", message: "设备数已满"),
      privateKey: privateKey
    )))]
    let subject = controller(
      privateKey: privateKey, storage: storage, transport: transport, clock: TestClock(baseDate)
    )
    let failedActivation = await subject.activate(testKey)
    precondition(failedActivation.status == .deviceLimit)
    precondition(failedActivation.maskedKey.isEmpty && storage.key == nil)
  }

  private static func testOfflineGraceAndHTTPClassification() async {
    precondition(LicenseController.classifyHTTP(200) == .success)
    precondition(LicenseController.classifyHTTP(429) == .retryable)
    precondition(LicenseController.classifyHTTP(500) == .retryable)
    precondition(LicenseController.classifyHTTP(599) == .retryable)
    precondition(LicenseController.classifyHTTP(400) == .rejected)
    precondition(LicenseController.classifyHTTP(302) == .rejected)

    let privateKey = Curve25519.Signing.PrivateKey()
    let storage = TestStorage()
    let transport = TestTransport()
    let clock = TestClock(baseDate)
    let installationID = LicenseController.derivedInstallationID(from: platformUUID)
    let signed = envelope(payload(installationID: installationID), privateKey: privateKey)
    transport.actions = [
      .response(response(signed)),
      .failure(TestFailure()),
      .response(response(Data(), status: 429)),
      .response(response(Data(), status: 500)),
      .response(response(Data(), status: 400)),
    ]
    let subject = controller(
      privateKey: privateKey, storage: storage, transport: transport, clock: clock
    )
    let activated = await subject.activate(testKey)
    precondition(activated.authorized)
    clock.value = baseDate.addingTimeInterval(900)
    let transportGrace = await subject.refresh()
    let rateLimitGrace = await subject.refresh()
    let serverGrace = await subject.refresh()
    let rejected = await subject.refresh()
    precondition(transportGrace.status == .offlineGrace)
    precondition(rateLimitGrace.status == .offlineGrace)
    precondition(serverGrace.status == .offlineGrace)
    precondition(rejected.status == .serverRejected)
    precondition(storage.envelope == nil)

    clock.value = baseDate
    transport.actions = [
      .response(response(envelope(payload(installationID: installationID), privateKey: privateKey))),
    ]
    let restored = await subject.refresh()
    precondition(restored.authorized && storage.envelope != nil)

    clock.value = baseDate.addingTimeInterval(900)
    let coldOffline = controller(
      privateKey: privateKey,
      storage: storage,
      transport: TestTransport(),
      clock: clock
    )
    let coldOfflineState = await coldOffline.currentState()
    precondition(coldOfflineState.status == .offlineGrace && coldOfflineState.authorized)
    precondition(
      coldOfflineState.offlineAvailableUntil
        == baseDate.addingTimeInterval(LicensePolicy.offlineGrace - 10)
    )

    clock.value = baseDate.addingTimeInterval(LicensePolicy.offlineGrace - 9)
    let coldExpired = controller(
      privateKey: privateKey,
      storage: storage,
      transport: TestTransport(),
      clock: clock
    )
    let coldExpiredState = await coldExpired.currentState()
    precondition(coldExpiredState.status == .verificationRequired)
    precondition(!coldExpiredState.authorized)
    precondition(
      coldExpiredState.offlineAvailableUntil
        == baseDate.addingTimeInterval(LicensePolicy.offlineGrace - 10)
    )

    transport.actions = [.failure(TestFailure())]
    let exactOfflineDeadline = LicensePolicy.offlineGrace - 10
    clock.value = baseDate.addingTimeInterval(exactOfflineDeadline)
    let justInside = await subject.refresh()
    precondition(justInside.authorized)
    transport.actions = [.failure(TestFailure())]
    clock.value = baseDate.addingTimeInterval(exactOfflineDeadline + 1)
    let boundary = await subject.refresh()
    precondition(!boundary.authorized && boundary.status == .unreachable)

    let initialStorage = TestStorage()
    initialStorage.envelope = storage.envelope
    let initialTransport = TestTransport()
    initialTransport.actions = [.failure(TestFailure())]
    let initial = controller(
      privateKey: privateKey,
      storage: initialStorage,
      transport: initialTransport,
      clock: TestClock(baseDate)
    )
    let initialActivation = await initial.activate(testKey)
    precondition(!initialActivation.authorized)
  }

  private static func testResponseLimitsAndFailClosedRules() async {
    let privateKey = Curve25519.Signing.PrivateKey()
    let storage = TestStorage()
    let transport = TestTransport()
    let clock = TestClock(baseDate)
    let installationID = LicenseController.derivedInstallationID(from: platformUUID)
    let signed = envelope(payload(installationID: installationID), privateKey: privateKey)
    transport.actions = [
      .response(response(signed)),
      .response(response(Data(repeating: 0x41, count: 1_025))),
      .failure(LicenseTransportError.responseTooLarge),
      .failure(LicenseTransportError.redirectBlocked),
    ]
    let subject = controller(
      privateKey: privateKey,
      storage: storage,
      transport: transport,
      clock: clock,
      maximumResponseBytes: 1_024
    )
    let activated = await subject.activate(testKey)
    precondition(activated.authorized)
    clock.value = baseDate.addingTimeInterval(900)
    for _ in 0..<3 {
      let state = await subject.refresh()
      precondition(!state.authorized && state.status == .invalidResponse)
    }

    let badSignatureTransport = TestTransport()
    var bad = signed
    bad[bad.count - 2] ^= 1
    badSignatureTransport.actions = [.response(response(bad))]
    let badSubject = controller(
      privateKey: privateKey,
      storage: storage,
      transport: badSignatureTransport,
      clock: clock,
      maximumResponseBytes: 1_024
    )
    let invalid = await badSubject.refresh()
    precondition(!invalid.authorized && invalid.status == .invalidResponse)
  }

  private static func testStableInstallationIdentity() async {
    precondition(
      LicenseController.derivedInstallationID(
        from: "00112233-4455-6677-8899-AABBCCDDEEFF"
      ) == "750a0def-6ce8-54aa-be2a-45d14b0b17d2"
    )
    let first = LicenseController.derivedInstallationID(from: platformUUID)
    let repeated = LicenseController.derivedInstallationID(from: platformUUID.uppercased())
    let different = LicenseController.derivedInstallationID(from: otherPlatformUUID)
    precondition(first == repeated && first != different)
    precondition(first[first.index(first.startIndex, offsetBy: 14)] == "5")
    precondition("89ab".contains(first[first.index(first.startIndex, offsetBy: 19)]))

    let hardwareStorage = TestStorage()
    let hardware = controller(
      privateKey: Curve25519.Signing.PrivateKey(),
      storage: hardwareStorage,
      transport: TestTransport(),
      clock: TestClock(baseDate),
      device: platformUUID
    )
    let hardwareState = await hardware.currentState()
    precondition(hardwareState.installationID == first)
    precondition(hardwareStorage.installationID == nil)

    let privateKey = Curve25519.Signing.PrivateKey()
    let storage = TestStorage()
    let one = controller(
      privateKey: privateKey,
      storage: storage,
      transport: TestTransport(),
      clock: TestClock(baseDate),
      device: nil
    )
    let firstFallback = (await one.currentState()).installationID
    let two = controller(
      privateKey: privateKey,
      storage: storage,
      transport: TestTransport(),
      clock: TestClock(baseDate),
      device: platformUUID
    )
    let repeatedFallback = await two.currentState()
    precondition(repeatedFallback.installationID == firstFallback)
    _ = await two.clear()
    precondition(storage.installationID == firstFallback)
  }

  private static func testLeaseWriteFailureDeletesOldCache() async {
    let privateKey = Curve25519.Signing.PrivateKey()
    let storage = TestStorage()
    let transport = TestTransport()
    let clock = TestClock(baseDate)
    let installationID = LicenseController.derivedInstallationID(from: platformUUID)
    let signed = envelope(payload(installationID: installationID), privateKey: privateKey)
    transport.actions = [.response(response(signed)), .response(response(signed))]
    let subject = controller(
      privateKey: privateKey, storage: storage, transport: transport, clock: clock
    )
    let activated = await subject.activate(testKey)
    precondition(activated.authorized)
    precondition(storage.envelope != nil)
    storage.failLeaseSave = true
    let failed = await subject.refresh()
    precondition(failed.status == .storageError && !failed.authorized)
    precondition(storage.envelope == nil)
  }

  private static func testKeyStorageFailureIsReported() async {
    let privateKey = Curve25519.Signing.PrivateKey()
    let storage = TestStorage()
    storage.failKeyLoad = true
    let subject = controller(
      privateKey: privateKey,
      storage: storage,
      transport: TestTransport(),
      clock: TestClock(baseDate)
    )
    let initial = await subject.currentState()
    let refreshed = await subject.refresh()
    precondition(initial.status == .storageError)
    precondition(refreshed.status == .storageError)
  }

  private static func testClearFailureCanRetry() async {
    let storage = TestStorage()
    storage.key = testKey
    storage.envelope = Data("signed-cache-placeholder".utf8)
    storage.failLeaseDelete = true
    let subject = controller(
      privateKey: Curve25519.Signing.PrivateKey(),
      storage: storage,
      transport: TestTransport(),
      clock: TestClock(baseDate)
    )
    let failed = await subject.clear()
    precondition(failed.status == .storageError)
    precondition(storage.key == nil && storage.envelope != nil)
    storage.failLeaseDelete = false
    let retried = await subject.clear()
    precondition(retried.status == .notActivated)
    precondition(storage.key == nil && storage.envelope == nil)
  }

  private static func testFallbackIdentityMustPersist() async {
    let storage = TestStorage()
    storage.failInstallationSave = true
    let transport = TestTransport()
    let subject = controller(
      privateKey: Curve25519.Signing.PrivateKey(),
      storage: storage,
      transport: transport,
      clock: TestClock(baseDate),
      device: nil
    )
    let initial = await subject.currentState()
    let activation = await subject.activate(testKey)
    let cleared = await subject.clear()
    let activationAfterClear = await subject.activate(testKey)
    precondition(initial.status == .storageError && initial.installationID.isEmpty)
    precondition(activation.status == .storageError && !activation.authorized)
    precondition(cleared.status == .storageError && cleared.installationID.isEmpty)
    precondition(cleared.message.contains("设备标识"))
    precondition(activationAfterClear.status == .storageError && !activationAfterClear.authorized)
    precondition(transport.requestBodies.isEmpty)
  }

  private static func testPrivateAtomicFile() {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("paletide-license-storage-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let storage = SystemLicenseStorage(
      stateRoot: root,
      keychainService: "com.feiaway.paletide.tests.\(UUID().uuidString)"
    )
    let first = Data("{\"payload\":1}".utf8)
    let second = Data("{\"payload\":2}".utf8)
    try! storage.saveLeaseEnvelope(first)
    try! storage.saveLeaseEnvelope(second)
    precondition(try! storage.loadLeaseEnvelope() == second)
    let attributes = try! FileManager.default.attributesOfItem(atPath: storage.leaseFileURL.path)
    precondition((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o600)
    try! Data(repeating: 0x41, count: 64 * 1024 + 1).write(to: storage.leaseFileURL)
    do {
      _ = try storage.loadLeaseEnvelope()
      preconditionFailure("Oversized lease cache was accepted")
    } catch { }
    let installationURL = root.appendingPathComponent("installation-id")
    try! Data(repeating: 0x41, count: 129).write(to: installationURL)
    do {
      _ = try storage.loadInstallationID()
      preconditionFailure("Oversized installation ID was accepted")
    } catch { }
  }
}
