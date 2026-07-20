import Foundation

struct AppVersion: Comparable, CustomStringConvertible, Sendable {
  let major: Int
  let minor: Int
  let patch: Int

  init?(_ rawValue: String) {
    let value = rawValue.hasPrefix("v") ? rawValue.dropFirst() : rawValue[...]
    let components = value.split(separator: ".", omittingEmptySubsequences: false)
    guard components.count == 3 else { return nil }

    var numbers: [Int] = []
    for component in components {
      guard !component.isEmpty,
        component.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }),
        component.count == 1 || component.first != "0",
        let number = Int(component)
      else { return nil }
      numbers.append(number)
    }

    major = numbers[0]
    minor = numbers[1]
    patch = numbers[2]
  }

  var description: String { "\(major).\(minor).\(patch)" }

  static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
    if lhs.major != rhs.major { return lhs.major < rhs.major }
    if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
    return lhs.patch < rhs.patch
  }
}

protocol AppUpdateChecking: Sendable {
  var currentVersion: String { get }
  var downloadURL: URL { get }
  func check() async throws -> AppUpdateResult
}

struct UpdateHTTPResponse: Sendable {
  let statusCode: Int
  let data: Data
}

protocol UpdateTransport: Sendable {
  func send(
    url: URL,
    headers: [String: String],
    timeout: TimeInterval,
    maximumResponseBytes: Int
  ) async throws -> UpdateHTTPResponse
}

protocol UpdateClock: Sendable {
  func now() -> Date
}

enum UpdateTransportError: Error, Equatable {
  case responseTooLarge
  case invalidResponse
  case redirectBlocked
  case connectivity
}

extension UpdateTransportError: LocalizedError {
  var errorDescription: String? {
    switch self {
    case .responseTooLarge, .invalidResponse, .redirectBlocked:
      return "GitHub 返回了无法验证的更新响应。"
    case .connectivity:
      return "暂时无法连接 GitHub，请检查网络后重试。"
    }
  }
}

enum AppUpdateCheckError: Error, Equatable {
  case invalidReleaseChannel
  case invalidCurrentVersion
  case invalidResponse
  case invalidTag
  case unavailableRelease
  case missingDMG
  case responseTooLarge
  case httpStatus(Int)
}

extension AppUpdateCheckError: LocalizedError {
  var errorDescription: String? {
    switch self {
    case .invalidReleaseChannel:
      return "更新通道配置异常，请安装更新版本后重试。"
    case .invalidCurrentVersion:
      return "无法识别当前应用版本。"
    case .invalidResponse, .invalidTag, .unavailableRelease, .missingDMG, .responseTooLarge:
      return "GitHub 最新版本信息暂时不可用，请稍后重试。"
    case .httpStatus(let status):
      return "GitHub 更新服务暂时不可用（HTTP \(status)）。"
    }
  }
}

private struct SystemUpdateClock: UpdateClock {
  func now() -> Date { Date() }
}

private final class UpdateNoRedirectDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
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

struct URLSessionUpdateTransport: UpdateTransport {
  func send(
    url: URL,
    headers: [String: String],
    timeout: TimeInterval,
    maximumResponseBytes: Int
  ) async throws -> UpdateHTTPResponse {
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    request.timeoutInterval = timeout
    for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }

    let configuration = URLSessionConfiguration.ephemeral
    configuration.httpCookieStorage = nil
    configuration.urlCredentialStorage = nil
    configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
    configuration.timeoutIntervalForRequest = timeout
    configuration.timeoutIntervalForResource = timeout
    let delegate = UpdateNoRedirectDelegate()
    let session = URLSession(configuration: configuration)
    defer { session.invalidateAndCancel() }

    do {
      let (bytes, response) = try await session.bytes(for: request, delegate: delegate)
      guard !delegate.blockedRedirect else { throw UpdateTransportError.redirectBlocked }
      guard let http = response as? HTTPURLResponse else {
        throw UpdateTransportError.invalidResponse
      }
      if http.expectedContentLength > Int64(maximumResponseBytes) {
        throw UpdateTransportError.responseTooLarge
      }

      var data = Data()
      data.reserveCapacity(min(maximumResponseBytes, max(0, Int(http.expectedContentLength))))
      for try await byte in bytes {
        guard data.count < maximumResponseBytes else {
          throw UpdateTransportError.responseTooLarge
        }
        data.append(byte)
      }
      return UpdateHTTPResponse(statusCode: http.statusCode, data: data)
    } catch let error as UpdateTransportError {
      throw error
    } catch {
      throw UpdateTransportError.connectivity
    }
  }
}

struct UpdateController: AppUpdateChecking {
  static let latestReleaseAPIURL = URL(
    string: "https://api.github.com/repos/Houtx/Paletide-App-Public-Release/releases/latest"
  )!
  static let stableDownloadURL = URL(
    string: "https://github.com/Houtx/Paletide-App-Public-Release/releases/latest/download/paletide-macos.dmg"
  )!
  static let releaseAssetName = "paletide-macos.dmg"
  static let maximumResponseBytes = 64 * 1024

  let currentVersion: String
  let downloadURL = stableDownloadURL
  private let transport: any UpdateTransport
  private let clock: any UpdateClock

  init(
    currentVersion: String = Bundle.main.object(
      forInfoDictionaryKey: "CFBundleShortVersionString"
    ) as? String ?? "unknown",
    transport: any UpdateTransport = URLSessionUpdateTransport(),
    clock: any UpdateClock = SystemUpdateClock()
  ) {
    self.currentVersion = currentVersion
    self.transport = transport
    self.clock = clock
  }

  func check() async throws -> AppUpdateResult {
    guard Self.isTrustedReleaseAPIURL(Self.latestReleaseAPIURL),
      Self.isTrustedDownloadURL(downloadURL)
    else { throw AppUpdateCheckError.invalidReleaseChannel }
    guard let current = AppVersion(currentVersion) else {
      throw AppUpdateCheckError.invalidCurrentVersion
    }

    let response = try await transport.send(
      url: Self.latestReleaseAPIURL,
      headers: [
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
        "User-Agent": "Paletide/\(currentVersion)",
      ],
      timeout: 12,
      maximumResponseBytes: Self.maximumResponseBytes
    )
    guard response.statusCode == 200 else {
      throw AppUpdateCheckError.httpStatus(response.statusCode)
    }
    guard !response.data.isEmpty else { throw AppUpdateCheckError.invalidResponse }
    guard response.data.count <= Self.maximumResponseBytes else {
      throw AppUpdateCheckError.responseTooLarge
    }

    let release: GitHubRelease
    do {
      release = try JSONDecoder().decode(GitHubRelease.self, from: response.data)
    } catch {
      throw AppUpdateCheckError.invalidResponse
    }
    guard release.draft != true, release.prerelease != true else {
      throw AppUpdateCheckError.unavailableRelease
    }
    guard let latest = AppVersion(release.tagName) else {
      throw AppUpdateCheckError.invalidTag
    }
    guard release.assets.contains(where: {
      $0.name == Self.releaseAssetName && $0.state == "uploaded" && $0.size > 0
    }) else {
      throw AppUpdateCheckError.missingDMG
    }

    return AppUpdateResult(
      currentVersion: current.description,
      latestVersion: latest.description,
      isUpdateAvailable: current < latest,
      checkedAt: clock.now()
    )
  }

  static func isTrustedReleaseAPIURL(_ url: URL) -> Bool {
    url.scheme?.lowercased() == "https"
      && url.host?.lowercased() == "api.github.com"
      && url.port == nil
      && url.user == nil
      && url.password == nil
      && url.query == nil
      && url.fragment == nil
      && url.path == "/repos/Houtx/Paletide-App-Public-Release/releases/latest"
  }

  static func isTrustedDownloadURL(_ url: URL) -> Bool {
    url.scheme?.lowercased() == "https"
      && url.host?.lowercased() == "github.com"
      && url.port == nil
      && url.user == nil
      && url.password == nil
      && url.query == nil
      && url.fragment == nil
      && url.path == "/Houtx/Paletide-App-Public-Release/releases/latest/download/paletide-macos.dmg"
  }

  private struct GitHubRelease: Decodable {
    let tagName: String
    let draft: Bool?
    let prerelease: Bool?
    let assets: [GitHubAsset]

    enum CodingKeys: String, CodingKey {
      case tagName = "tag_name"
      case draft
      case prerelease
      case assets
    }
  }

  private struct GitHubAsset: Decodable {
    let name: String
    let state: String
    let size: Int64
  }
}
