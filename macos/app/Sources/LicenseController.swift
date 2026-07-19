import CryptoKit
import Foundation
import IOKit
import Security

private let maximumStoredLeaseBytes = 64 * 1024
private let maximumStoredInstallationIDBytes = 128

enum LicensePolicy {
  static let backgroundRefreshInterval: TimeInterval = 15 * 60
  static let offlineGrace: TimeInterval = 48 * 60 * 60
}

enum LicenseStatus: String, Codable, Sendable {
  case notActivated = "not_activated"
  case verificationRequired = "verification_required"
  case active
  case offlineGrace = "offline_grace"
  case revoked
  case expired
  case invalid
  case deviceLimit = "device_limit"
  case unreachable
  case serverRejected = "server_rejected"
  case invalidResponse = "invalid_response"
  case storageError = "storage_error"
}

struct LicenseState: Equatable, Sendable {
  let status: LicenseStatus
  let authorized: Bool
  let message: String
  let installationID: String
  let maskedKey: String
  let licenseExpiresAt: Date?
  let lastCheckedAt: Date?
  let onlineLeaseExpiresAt: Date?
  let offlineAvailableUntil: Date?
}

struct LicenseConfiguration: Sendable {
  let productID: String
  let endpoint: URL
  let appVersion: String
  let publicKey: Data
  let stateRoot: URL
  let requestTimeout: TimeInterval
  let maximumResponseBytes: Int
  let offlineGrace: TimeInterval
  let allowedClockSkew: TimeInterval
  let maximumLeaseDuration: TimeInterval

  static func production(
    appVersion: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
      ?? "unknown",
    stateRoot: URL = LicenseController.defaultStateRoot
  ) -> LicenseConfiguration {
    LicenseConfiguration(
      productID: "paletide",
      endpoint: URL(string: "https://license.haoyunqiankun.com/v1/check")!,
      appVersion: appVersion,
      publicKey: Data(base64Encoded: "D07FYysf/WaNa6jcvJvrYImvAguedXFWlS6zeM8+Lbc=")!,
      stateRoot: stateRoot,
      requestTimeout: 10,
      maximumResponseBytes: 64 * 1024,
      offlineGrace: LicensePolicy.offlineGrace,
      allowedClockSkew: 5 * 60,
      maximumLeaseDuration: 24 * 60 * 60
    )
  }
}

struct LicenseHTTPResponse: Sendable {
  let statusCode: Int
  let data: Data
}

protocol LicenseTransport: Sendable {
  func send(
    url: URL,
    body: Data,
    headers: [String: String],
    timeout: TimeInterval,
    maximumResponseBytes: Int
  ) async throws -> LicenseHTTPResponse
}

protocol LicenseClock: Sendable {
  func now() -> Date
}

protocol LicenseDeviceProviding: Sendable {
  func platformUUID() -> String?
}

protocol LicenseNonceProviding: Sendable {
  func nonce() -> String
}

protocol LicenseStorage: Sendable {
  var leaseFileURL: URL { get }
  func loadLicenseKey() throws -> String?
  func saveLicenseKey(_ key: String) throws
  func deleteLicenseKey() throws
  func loadInstallationID() throws -> String?
  func saveInstallationID(_ installationID: String) throws
  func loadLeaseEnvelope() throws -> Data?
  func saveLeaseEnvelope(_ envelope: Data) throws
  func deleteLeaseEnvelope() throws
}

enum LicenseTransportError: Error, Equatable {
  case responseTooLarge
  case invalidResponse
  case redirectBlocked
  case connectivity(String)
}

private struct SystemLicenseClock: LicenseClock {
  func now() -> Date { Date() }
}

private struct SystemLicenseNonceProvider: LicenseNonceProviding {
  func nonce() -> String {
    UUID().uuidString.replacingOccurrences(of: "-", with: "")
  }
}

private struct SystemLicenseDeviceProvider: LicenseDeviceProviding {
  func platformUUID() -> String? {
    let service = IOServiceGetMatchingService(
      kIOMainPortDefault,
      IOServiceMatching("IOPlatformExpertDevice")
    )
    guard service != 0 else { return nil }
    defer { IOObjectRelease(service) }
    guard let value = IORegistryEntryCreateCFProperty(
      service,
      "IOPlatformUUID" as CFString,
      kCFAllocatorDefault,
      0
    )?.takeRetainedValue() as? String else { return nil }
    let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    return UUID(uuidString: normalized) == nil ? nil : normalized
  }
}

private final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
  private let lock = NSLock()
  private var didBlockRedirect = false

  func urlSession(
    _: URLSession,
    task _: URLSessionTask,
    willPerformHTTPRedirection _: HTTPURLResponse,
    newRequest _: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    lock.lock()
    didBlockRedirect = true
    lock.unlock()
    completionHandler(nil)
  }

  var blockedRedirect: Bool {
    lock.lock()
    defer { lock.unlock() }
    return didBlockRedirect
  }
}

struct URLSessionLicenseTransport: LicenseTransport {
  func send(
    url: URL,
    body: Data,
    headers: [String: String],
    timeout: TimeInterval,
    maximumResponseBytes: Int
  ) async throws -> LicenseHTTPResponse {
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.httpBody = body
    request.timeoutInterval = timeout
    for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }

    let configuration = URLSessionConfiguration.ephemeral
    configuration.httpCookieStorage = nil
    configuration.urlCredentialStorage = nil
    configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
    configuration.timeoutIntervalForRequest = timeout
    configuration.timeoutIntervalForResource = timeout
    let delegate = NoRedirectDelegate()
    let session = URLSession(configuration: configuration)
    defer { session.invalidateAndCancel() }
    do {
      let (bytes, response) = try await session.bytes(for: request, delegate: delegate)
      guard !delegate.blockedRedirect else { throw LicenseTransportError.redirectBlocked }
      guard let http = response as? HTTPURLResponse else {
        throw LicenseTransportError.invalidResponse
      }
      if http.expectedContentLength > Int64(maximumResponseBytes) {
        throw LicenseTransportError.responseTooLarge
      }
      var data = Data()
      data.reserveCapacity(min(maximumResponseBytes, max(0, Int(http.expectedContentLength))))
      for try await byte in bytes {
        guard data.count < maximumResponseBytes else {
          throw LicenseTransportError.responseTooLarge
        }
        data.append(byte)
      }
      return LicenseHTTPResponse(statusCode: http.statusCode, data: data)
    } catch let error as LicenseTransportError {
      throw error
    } catch {
      throw LicenseTransportError.connectivity("授权服务器暂时不可用")
    }
  }
}

final class SystemLicenseStorage: LicenseStorage, @unchecked Sendable {
  let stateRoot: URL
  let leaseFileURL: URL
  private let installationFileURL: URL
  private let keychainService: String
  private let keychainAccount: String
  private let fileManager: FileManager

  init(
    stateRoot: URL,
    keychainService: String = "com.feiaway.paletide.license",
    keychainAccount: String = "paletide",
    fileManager: FileManager = .default
  ) {
    self.stateRoot = stateRoot
    leaseFileURL = stateRoot.appendingPathComponent("license-lease.json", isDirectory: false)
    installationFileURL = stateRoot.appendingPathComponent("installation-id", isDirectory: false)
    self.keychainService = keychainService
    self.keychainAccount = keychainAccount
    self.fileManager = fileManager
  }

  func loadLicenseKey() throws -> String? {
    var query = keychainQuery
    query[kSecReturnData] = true
    query[kSecMatchLimit] = kSecMatchLimitOne
    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess, let data = result as? Data,
          let value = String(data: data, encoding: .utf8) else {
      throw StorageError.keychain(status)
    }
    return value
  }

  func saveLicenseKey(_ key: String) throws {
    let data = Data(key.utf8)
    let attributes: [CFString: Any] = [
      kSecValueData: data,
      kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    let updateStatus = SecItemUpdate(keychainQuery as CFDictionary, attributes as CFDictionary)
    if updateStatus == errSecSuccess { return }
    guard updateStatus == errSecItemNotFound else { throw StorageError.keychain(updateStatus) }
    var item = keychainQuery
    for (key, value) in attributes { item[key] = value }
    let addStatus = SecItemAdd(item as CFDictionary, nil)
    guard addStatus == errSecSuccess else { throw StorageError.keychain(addStatus) }
  }

  func deleteLicenseKey() throws {
    let status = SecItemDelete(keychainQuery as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw StorageError.keychain(status)
    }
  }

  func loadInstallationID() throws -> String? {
    try readPrivateText(at: installationFileURL, maximumBytes: maximumStoredInstallationIDBytes)
  }
  func saveInstallationID(_ installationID: String) throws {
    try writePrivate(Data((installationID + "\n").utf8), to: installationFileURL)
  }
  func loadLeaseEnvelope() throws -> Data? {
    guard fileManager.fileExists(atPath: leaseFileURL.path) else { return nil }
    let size = try fileManager.attributesOfItem(atPath: leaseFileURL.path)[.size] as? NSNumber
    guard let size, size.intValue <= maximumStoredLeaseBytes else { throw StorageError.fileTooLarge }
    return try Data(contentsOf: leaseFileURL, options: .mappedIfSafe)
  }
  func saveLeaseEnvelope(_ envelope: Data) throws { try writePrivate(envelope, to: leaseFileURL) }
  func deleteLeaseEnvelope() throws {
    if fileManager.fileExists(atPath: leaseFileURL.path) { try fileManager.removeItem(at: leaseFileURL) }
  }

  private var keychainQuery: [CFString: Any] {
    [
      kSecClass: kSecClassGenericPassword,
      kSecAttrService: keychainService,
      kSecAttrAccount: keychainAccount,
    ]
  }

  private func readPrivateText(at url: URL, maximumBytes: Int) throws -> String? {
    guard fileManager.fileExists(atPath: url.path) else { return nil }
    let size = try fileManager.attributesOfItem(atPath: url.path)[.size] as? NSNumber
    guard let size, size.intValue <= maximumBytes else { throw StorageError.fileTooLarge }
    return try String(contentsOf: url, encoding: .utf8)
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private func writePrivate(_ data: Data, to url: URL) throws {
    try fileManager.createDirectory(
      at: stateRoot,
      withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700]
    )
    try? fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: stateRoot.path)
    let temporary = stateRoot.appendingPathComponent(".tmp-\(UUID().uuidString)")
    guard fileManager.createFile(
      atPath: temporary.path,
      contents: nil,
      attributes: [.posixPermissions: 0o600]
    ) else { throw StorageError.writeFailed }
    do {
      let handle = try FileHandle(forWritingTo: temporary)
      try handle.write(contentsOf: data)
      try handle.synchronize()
      try handle.close()
      try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: temporary.path)
      if fileManager.fileExists(atPath: url.path) {
        _ = try fileManager.replaceItemAt(
          url,
          withItemAt: temporary,
          backupItemName: nil,
          options: .usingNewMetadataOnly
        )
      } else {
        try fileManager.moveItem(at: temporary, to: url)
      }
      try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    } catch {
      try? fileManager.removeItem(at: temporary)
      throw error
    }
  }

  private enum StorageError: Error {
    case keychain(OSStatus)
    case writeFailed
    case fileTooLarge
  }
}

struct LicensePayload: Equatable, Sendable {
  let schemaVersion: Int
  let productID: String
  let installationID: String
  let nonce: String
  let status: String
  let message: String
  let customer: String
  let licenseExpiresAtText: String
  let issuedAtText: String
  let validUntilText: String
  let licenseExpiresAt: Date?
  let issuedAt: Date
  let validUntil: Date
}

enum LicenseCanonicalJSON {
  static func encode(_ payload: LicensePayload) -> Data {
    let fields = [
      "\"customer\":\(quoted(payload.customer))",
      "\"installation_id\":\(quoted(payload.installationID))",
      "\"issued_at\":\(quoted(payload.issuedAtText))",
      "\"license_expires_at\":\(quoted(payload.licenseExpiresAtText))",
      "\"message\":\(quoted(payload.message))",
      "\"nonce\":\(quoted(payload.nonce))",
      "\"product_id\":\(quoted(payload.productID))",
      "\"schema_version\":\(payload.schemaVersion)",
      "\"status\":\(quoted(payload.status))",
      "\"valid_until\":\(quoted(payload.validUntilText))",
    ]
    return Data(("{" + fields.joined(separator: ",") + "}").utf8)
  }

  private static func quoted(_ value: String) -> String {
    var output = "\""
    for scalar in value.unicodeScalars {
      switch scalar.value {
      case 0x08: output += "\\b"
      case 0x09: output += "\\t"
      case 0x0A: output += "\\n"
      case 0x0C: output += "\\f"
      case 0x0D: output += "\\r"
      case 0x22: output += "\\\""
      case 0x5C: output += "\\\\"
      case 0x00...0x1F: output += String(format: "\\u%04x", scalar.value)
      default: output.unicodeScalars.append(scalar)
      }
    }
    return output + "\""
  }
}

private struct VerifiedLicenseEnvelope: Sendable {
  let payload: LicensePayload
  let rawData: Data
}

private struct LicenseEnvelopeVerifier {
  let configuration: LicenseConfiguration
  let installationID: String
  let now: Date

  func verify(
    _ data: Data,
    expectedNonce: String?,
    requireCurrentLease: Bool
  ) throws -> VerifiedLicenseEnvelope {
    guard !data.isEmpty, data.count <= configuration.maximumResponseBytes else {
      throw VerificationError.responseTooLarge
    }
    guard let envelope = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          Set(envelope.keys) == Set(["payload", "signature"]),
          let object = envelope["payload"] as? [String: Any],
          let signatureText = envelope["signature"] as? String else {
      throw VerificationError.schema
    }
    let expectedKeys: Set<String> = [
      "schema_version", "product_id", "installation_id", "nonce", "status", "message",
      "customer", "license_expires_at", "issued_at", "valid_until",
    ]
    guard Set(object.keys) == expectedKeys,
          let schemaNumber = object["schema_version"] as? NSNumber,
          String(cString: schemaNumber.objCType) != "c",
          schemaNumber.intValue == 1,
          schemaNumber.doubleValue == 1,
          let productID = object["product_id"] as? String,
          let responseInstallationID = object["installation_id"] as? String,
          let nonce = object["nonce"] as? String,
          let status = object["status"] as? String,
          let message = object["message"] as? String,
          let customer = object["customer"] as? String,
          let expiresText = object["license_expires_at"] as? String,
          let issuedText = object["issued_at"] as? String,
          let validText = object["valid_until"] as? String else {
      throw VerificationError.schema
    }
    guard productID == configuration.productID else { throw VerificationError.product }
    guard responseInstallationID == installationID else { throw VerificationError.installation }
    guard UUID(uuidString: responseInstallationID) != nil else { throw VerificationError.installation }
    guard (10...100).contains(nonce.unicodeScalars.count),
          expectedNonce == nil || nonce == expectedNonce else {
      throw VerificationError.nonce
    }
    guard ["active", "revoked", "expired", "invalid", "device_limit"].contains(status),
          !message.isEmpty, message.unicodeScalars.count <= 1_000,
          customer.unicodeScalars.count <= 200 else { throw VerificationError.schema }
    let issuedAt = try parseTimestamp(issuedText)
    let validUntil = try parseTimestamp(validText)
    let expiresAt = expiresText.isEmpty ? nil : try parseTimestamp(expiresText)
    guard issuedAt <= now.addingTimeInterval(configuration.allowedClockSkew),
          validUntil > issuedAt,
          validUntil.timeIntervalSince(issuedAt) <= configuration.maximumLeaseDuration,
          !requireCurrentLease || validUntil > now else { throw VerificationError.time }
    let payload = LicensePayload(
      schemaVersion: 1,
      productID: productID,
      installationID: responseInstallationID,
      nonce: nonce,
      status: status,
      message: message,
      customer: customer,
      licenseExpiresAtText: expiresText,
      issuedAtText: issuedText,
      validUntilText: validText,
      licenseExpiresAt: expiresAt,
      issuedAt: issuedAt,
      validUntil: validUntil
    )
    guard let signature = Data(base64Encoded: signatureText),
          signature.count == 64,
          signature.base64EncodedString() == signatureText,
          configuration.publicKey.count == 32,
          let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: configuration.publicKey),
          publicKey.isValidSignature(signature, for: LicenseCanonicalJSON.encode(payload)) else {
      throw VerificationError.signature
    }
    return VerifiedLicenseEnvelope(payload: payload, rawData: data)
  }

  private func parseTimestamp(_ text: String) throws -> Date {
    guard text.range(
      of: #"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,9})?Z$"#,
      options: .regularExpression
    ) != nil else { throw VerificationError.time }
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let value = formatter.date(from: text) { return value }
    formatter.formatOptions = [.withInternetDateTime]
    guard let value = formatter.date(from: text) else { throw VerificationError.time }
    return value
  }

  private enum VerificationError: Error {
    case responseTooLarge
    case schema
    case signature
    case product
    case installation
    case nonce
    case time
  }
}

actor LicenseController {
  static let leaseFileName = "license-lease.json"
  static var defaultStateRoot: URL {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Paletide", isDirectory: true)
  }

  nonisolated let leaseFileURL: URL
  private let configuration: LicenseConfiguration
  private let storage: any LicenseStorage
  private let transport: any LicenseTransport
  private let clock: any LicenseClock
  private let deviceProvider: any LicenseDeviceProviding
  private let nonceProvider: any LicenseNonceProviding
  private let installationID: String
  private let identityReady: Bool
  private var initialStateLoaded = false
  private var state: LicenseState

  init(
    configuration: LicenseConfiguration = .production(),
    storage: (any LicenseStorage)? = nil,
    transport: any LicenseTransport = URLSessionLicenseTransport(),
    clock: any LicenseClock = SystemLicenseClock(),
    deviceProvider: any LicenseDeviceProviding = SystemLicenseDeviceProvider(),
    nonceProvider: any LicenseNonceProviding = SystemLicenseNonceProvider()
  ) {
    self.configuration = configuration
    let selectedStorage = storage ?? SystemLicenseStorage(stateRoot: configuration.stateRoot)
    self.storage = selectedStorage
    self.transport = transport
    self.clock = clock
    self.deviceProvider = deviceProvider
    self.nonceProvider = nonceProvider
    leaseFileURL = selectedStorage.leaseFileURL
    let identity = Self.resolveInstallationID(storage: selectedStorage, device: deviceProvider)
    installationID = identity.installationID
    identityReady = identity.ready
    state = LicenseState(
      status: .notActivated,
      authorized: false,
      message: "请输入授权码激活",
      installationID: installationID,
      maskedKey: "",
      licenseExpiresAt: nil,
      lastCheckedAt: nil,
      onlineLeaseExpiresAt: nil,
      offlineAvailableUntil: nil
    )
    if !identity.ready {
      state = LicenseState(
        status: .storageError,
        authorized: false,
        message: "无法安全保存本机设备标识",
        installationID: "",
        maskedKey: "",
        licenseExpiresAt: nil,
        lastCheckedAt: nil,
        onlineLeaseExpiresAt: nil,
        offlineAvailableUntil: nil
      )
    }
  }

  func currentState() -> LicenseState {
    guard identityReady else { return state }
    if !initialStateLoaded {
      state = Self.loadInitialState(
        configuration: configuration,
        storage: storage,
        installationID: installationID,
        now: clock.now()
      )
      initialStateLoaded = true
    }
    return state
  }

  func activate(_ submittedKey: String) async -> LicenseState {
    initialStateLoaded = true
    guard identityReady else { return state }
    guard let key = Self.normalizeKey(submittedKey) else {
      state = unauthorized(.invalid, "授权码格式无效", key: "")
      return state
    }
    let result = await checkOnline(key: key, allowOfflineGrace: false)
    guard result.status == .active, result.authorized, let envelope = result.envelope else {
      let storedKey = (try? storage.loadLicenseKey()).flatMap(Self.normalizeKey)
      state = Self.replacingMaskedKey(in: result.state, with: storedKey.map(Self.mask) ?? "")
      return state
    }
    do {
      try storage.saveLicenseKey(key)
      try storage.saveLeaseEnvelope(envelope)
      state = result.state
    } catch {
      try? storage.deleteLicenseKey()
      try? storage.deleteLeaseEnvelope()
      state = unauthorized(.storageError, "无法安全保存授权，请重试", key: "")
    }
    return state
  }

  func refresh() async -> LicenseState {
    initialStateLoaded = true
    guard identityReady else { return state }
    let loadedKey: String?
    do {
      loadedKey = try storage.loadLicenseKey()
    } catch {
      state = unauthorized(.storageError, "无法读取钥匙串中的授权码", key: "")
      return state
    }
    guard let loadedKey, let key = Self.normalizeKey(loadedKey) else {
      state = unauthorized(.notActivated, "请输入授权码激活", key: "")
      return state
    }
    let result = await checkOnline(key: key, allowOfflineGrace: true)
    if let envelope = result.envelope {
      do {
        try storage.saveLeaseEnvelope(envelope)
      } catch {
        try? storage.deleteLeaseEnvelope()
        state = unauthorized(.storageError, "无法安全保存授权状态", key: key)
        return state
      }
    } else if !result.authorized && result.status != .offlineGrace {
      // Malformed, unsigned, or explicitly rejected online responses fail
      // closed for the background injector as well as the SwiftUI process.
      try? storage.deleteLeaseEnvelope()
    }
    state = result.state
    return state
  }

  func clear() -> LicenseState {
    initialStateLoaded = true
    var deletionFailed = false
    do { try storage.deleteLeaseEnvelope() } catch { deletionFailed = true }
    do { try storage.deleteLicenseKey() } catch { deletionFailed = true }
    if !identityReady {
      let message = deletionFailed
        ? "无法完全清除授权信息，也无法安全保存本机设备标识"
        : "无法安全保存本机设备标识，请检查磁盘后重新打开 Paletide"
      let remainingKey = (try? storage.loadLicenseKey()).flatMap(Self.normalizeKey) ?? ""
      state = unauthorized(.storageError, message, key: remainingKey)
    } else if !deletionFailed {
      state = unauthorized(.notActivated, "请输入授权码激活", key: "")
    } else {
      let remainingKey = (try? storage.loadLicenseKey()).flatMap(Self.normalizeKey) ?? ""
      state = unauthorized(.storageError, "无法完全清除授权信息，请重试", key: remainingKey)
    }
    return state
  }

  private func checkOnline(key: String, allowOfflineGrace: Bool) async -> CheckResult {
    let requestNonce = nonceProvider.nonce()
    let bodyObject: [String: Any] = [
      "license_key": key,
      "installation_id": installationID,
      "product_id": configuration.productID,
      "version": configuration.appVersion,
      "nonce": requestNonce,
    ]
    guard let body = try? JSONSerialization.data(withJSONObject: bodyObject, options: [.sortedKeys]) else {
      return CheckResult(state: unauthorized(.invalidResponse, "无法创建授权请求", key: key))
    }
    let response: LicenseHTTPResponse
    do {
      response = try await transport.send(
        url: configuration.endpoint,
        body: body,
        headers: [
          "Accept": "application/json",
          "Content-Type": "application/json",
          "User-Agent": "paletide/\(configuration.appVersion)",
        ],
        timeout: configuration.requestTimeout,
        maximumResponseBytes: configuration.maximumResponseBytes
      )
    } catch let error as LicenseTransportError {
      switch error {
      case .responseTooLarge, .invalidResponse, .redirectBlocked:
        return CheckResult(state: unauthorized(.invalidResponse, "授权服务响应无效", key: key))
      case .connectivity:
        return offlineFailure(key: key, allowed: allowOfflineGrace)
      }
    } catch {
      return offlineFailure(key: key, allowed: allowOfflineGrace)
    }
    guard response.data.count <= configuration.maximumResponseBytes else {
      return CheckResult(state: unauthorized(.invalidResponse, "授权服务响应过大", key: key))
    }
    switch Self.classifyHTTP(response.statusCode) {
    case .retryable:
      return offlineFailure(key: key, allowed: allowOfflineGrace)
    case .rejected:
      return CheckResult(state: unauthorized(.serverRejected, "授权服务器拒绝了请求", key: key))
    case .success:
      break
    }
    do {
      let verified = try LicenseEnvelopeVerifier(
        configuration: configuration,
        installationID: installationID,
        now: clock.now()
      ).verify(response.data, expectedNonce: requestNonce, requireCurrentLease: true)
      let payloadState = Self.state(
        from: verified.payload,
        installationID: installationID,
        key: key,
        now: clock.now(),
        offlineGrace: configuration.offlineGrace
      )
      return CheckResult(state: payloadState, envelope: verified.rawData)
    } catch {
      return CheckResult(state: unauthorized(.invalidResponse, "授权服务响应校验失败", key: key))
    }
  }

  private func offlineFailure(key: String, allowed: Bool) -> CheckResult {
    guard allowed, let data = try? storage.loadLeaseEnvelope() else {
      return CheckResult(state: unauthorized(.unreachable, "暂时无法连接授权服务器", key: key))
    }
    do {
      let now = clock.now()
      let verified = try LicenseEnvelopeVerifier(
        configuration: configuration,
        installationID: installationID,
        now: now
      ).verify(data, expectedNonce: nil, requireCurrentLease: false)
      let payload = verified.payload
      guard payload.status == "active",
            payload.licenseExpiresAt == nil || payload.licenseExpiresAt! > now,
            now <= payload.issuedAt.addingTimeInterval(configuration.offlineGrace) else {
        return CheckResult(state: unauthorized(
          .unreachable,
          "断网可用期限已结束，请联网刷新授权",
          key: key
        ))
      }
      return CheckResult(state: LicenseState(
        status: .offlineGrace,
        authorized: true,
        message: "暂时无法连接授权服务器，正在使用本机离线授权",
        installationID: installationID,
        maskedKey: Self.mask(key),
        licenseExpiresAt: payload.licenseExpiresAt,
        lastCheckedAt: payload.issuedAt,
        onlineLeaseExpiresAt: payload.validUntil,
        offlineAvailableUntil: Self.offlineAvailableUntil(
          for: payload,
          offlineGrace: configuration.offlineGrace
        )
      ))
    } catch {
      return CheckResult(state: unauthorized(
        .unreachable,
        "本机授权缓存无法验证，需要联网刷新",
        key: key
      ))
    }
  }

  private func unauthorized(_ status: LicenseStatus, _ message: String, key: String) -> LicenseState {
    LicenseState(
      status: status,
      authorized: false,
      message: message,
      installationID: installationID,
      maskedKey: Self.mask(key),
      licenseExpiresAt: nil,
      lastCheckedAt: nil,
      onlineLeaseExpiresAt: nil,
      offlineAvailableUntil: nil
    )
  }

  enum HTTPDisposition: Equatable { case success, retryable, rejected }
  static func classifyHTTP(_ statusCode: Int) -> HTTPDisposition {
    if statusCode == 200 { return .success }
    if statusCode == 429 || (500...599).contains(statusCode) { return .retryable }
    return .rejected
  }

  static func derivedInstallationID(from platformUUID: String) -> String {
    let normalized = platformUUID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    let domain = Data("com.feiaway.paletide.installation-id.v1\u{0}".utf8)
    let digest = SHA256.hash(data: domain + Data(normalized.utf8))
    var bytes = Array(digest.prefix(16))
    bytes[6] = (bytes[6] & 0x0F) | 0x50
    bytes[8] = (bytes[8] & 0x3F) | 0x80
    let tuple: uuid_t = (
      bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
      bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
    )
    return UUID(uuid: tuple).uuidString.lowercased()
  }

  private struct InstallationResolution {
    let installationID: String
    let ready: Bool
  }

  private static func resolveInstallationID(
    storage: any LicenseStorage,
    device: any LicenseDeviceProviding
  ) -> InstallationResolution {
    if let saved = try? storage.loadInstallationID(), UUID(uuidString: saved) != nil {
      return InstallationResolution(installationID: saved.lowercased(), ready: true)
    }
    if let raw = device.platformUUID(), UUID(uuidString: raw) != nil {
      return InstallationResolution(installationID: derivedInstallationID(from: raw), ready: true)
    }
    let generated = UUID().uuidString.lowercased()
    do {
      try storage.saveInstallationID(generated)
      return InstallationResolution(installationID: generated, ready: true)
    } catch {
      return InstallationResolution(installationID: "", ready: false)
    }
  }

  private static func normalizeKey(_ value: String) -> String? {
    let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    guard normalized.range(
      of: #"^PALE-[A-F0-9]{8}(?:-[A-F0-9]{8}){3}$"#,
      options: .regularExpression
    ) != nil else { return nil }
    return normalized
  }

  private static func mask(_ key: String) -> String {
    guard !key.isEmpty, let suffix = key.split(separator: "-").last else { return "" }
    return "PALE-****-****-****-\(suffix)"
  }

  private static func replacingMaskedKey(in state: LicenseState, with maskedKey: String) -> LicenseState {
    LicenseState(
      status: state.status,
      authorized: state.authorized,
      message: state.message,
      installationID: state.installationID,
      maskedKey: maskedKey,
      licenseExpiresAt: state.licenseExpiresAt,
      lastCheckedAt: state.lastCheckedAt,
      onlineLeaseExpiresAt: state.onlineLeaseExpiresAt,
      offlineAvailableUntil: state.offlineAvailableUntil
    )
  }

  private static func state(
    from payload: LicensePayload,
    installationID: String,
    key: String,
    now: Date,
    offlineGrace: TimeInterval
  ) -> LicenseState {
    var status = LicenseStatus(rawValue: payload.status) ?? .invalid
    var message = payload.message
    var authorized = status == .active
    if authorized, let expiry = payload.licenseExpiresAt, expiry <= now {
      status = .expired
      authorized = false
      message = "授权已到期"
    }
    return LicenseState(
      status: status,
      authorized: authorized,
      message: message,
      installationID: installationID,
      maskedKey: mask(key),
      licenseExpiresAt: payload.licenseExpiresAt,
      lastCheckedAt: payload.issuedAt,
      onlineLeaseExpiresAt: payload.validUntil,
      offlineAvailableUntil: authorized
        ? offlineAvailableUntil(for: payload, offlineGrace: offlineGrace)
        : nil
    )
  }

  private static func offlineAvailableUntil(
    for payload: LicensePayload,
    offlineGrace: TimeInterval
  ) -> Date {
    let graceDeadline = payload.issuedAt.addingTimeInterval(offlineGrace)
    return payload.licenseExpiresAt.map { min(graceDeadline, $0) } ?? graceDeadline
  }

  private static func loadInitialState(
    configuration: LicenseConfiguration,
    storage: any LicenseStorage,
    installationID: String,
    now: Date
  ) -> LicenseState {
    let loaded: String?
    do {
      loaded = try storage.loadLicenseKey()
    } catch {
      return LicenseState(
        status: .storageError, authorized: false, message: "无法读取钥匙串中的授权码",
        installationID: installationID, maskedKey: "", licenseExpiresAt: nil,
        lastCheckedAt: nil, onlineLeaseExpiresAt: nil, offlineAvailableUntil: nil
      )
    }
    guard let loaded, let key = normalizeKey(loaded) else {
      return LicenseState(
        status: .notActivated, authorized: false, message: "请输入授权码激活",
        installationID: installationID, maskedKey: "", licenseExpiresAt: nil,
        lastCheckedAt: nil, onlineLeaseExpiresAt: nil, offlineAvailableUntil: nil
      )
    }
    guard let data = try? storage.loadLeaseEnvelope(),
          let verified = try? LicenseEnvelopeVerifier(
            configuration: configuration,
            installationID: installationID,
            now: now
          ).verify(data, expectedNonce: nil, requireCurrentLease: false) else {
      return LicenseState(
        status: .verificationRequired, authorized: false, message: "需要联网验证授权",
        installationID: installationID, maskedKey: mask(key), licenseExpiresAt: nil,
        lastCheckedAt: nil, onlineLeaseExpiresAt: nil, offlineAvailableUntil: nil
      )
    }
    let cachedState = state(
      from: verified.payload,
      installationID: installationID,
      key: key,
      now: now,
      offlineGrace: configuration.offlineGrace
    )
    guard cachedState.authorized else { return cachedState }
    if verified.payload.validUntil <= now {
      if let offlineAvailableUntil = cachedState.offlineAvailableUntil,
         offlineAvailableUntil >= now {
        return LicenseState(
          status: .offlineGrace,
          authorized: true,
          message: "正在使用本地签名授权，联网后将自动刷新",
          installationID: installationID,
          maskedKey: mask(key),
          licenseExpiresAt: verified.payload.licenseExpiresAt,
          lastCheckedAt: verified.payload.issuedAt,
          onlineLeaseExpiresAt: verified.payload.validUntil,
          offlineAvailableUntil: cachedState.offlineAvailableUntil
        )
      }
      return LicenseState(
        status: .verificationRequired, authorized: false, message: "需要联网刷新授权",
        installationID: installationID, maskedKey: mask(key),
        licenseExpiresAt: verified.payload.licenseExpiresAt,
        lastCheckedAt: verified.payload.issuedAt,
        onlineLeaseExpiresAt: verified.payload.validUntil,
        offlineAvailableUntil: cachedState.offlineAvailableUntil
      )
    }
    return cachedState
  }

  private struct CheckResult {
    let state: LicenseState
    let envelope: Data?
    var status: LicenseStatus { state.status }
    var authorized: Bool { state.authorized }
    init(state: LicenseState, envelope: Data? = nil) {
      self.state = state
      self.envelope = envelope
    }
  }
}
