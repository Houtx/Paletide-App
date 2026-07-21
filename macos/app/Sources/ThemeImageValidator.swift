import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ThemeImageFormat: String, Sendable {
  case png
  case jpeg
  case webp
  case heic
  case tiff
}

struct ThemeImageInspection: Equatable, Sendable {
  let format: ThemeImageFormat
  let width: Int
  let height: Int
  let byteCount: Int64
  let canonicalFileExtension: String
  let mimeType: String
}

enum ThemeImageValidationError: LocalizedError, Equatable {
  case nonLocalFile(purpose: String, fileName: String)
  case inaccessible(purpose: String, fileName: String)
  case symbolicLink(purpose: String, fileName: String)
  case notRegularFile(purpose: String, fileName: String)
  case emptyFile(purpose: String, fileName: String)
  case fileTooLarge(purpose: String, fileName: String, byteCount: Int64, limit: Int64)
  case unsupportedFormat(purpose: String, fileName: String, detectedFormat: String?)
  case invalidDimensions(purpose: String, fileName: String)
  case dimensionsTooLarge(
    purpose: String,
    fileName: String,
    width: Int64,
    height: Int64,
    limit: Int64
  )
  case tooManyPixels(
    purpose: String,
    fileName: String,
    width: Int64,
    height: Int64,
    pixelCount: Int64,
    limit: Int64
  )
  case decodeFailed(purpose: String, fileName: String)

  var errorDescription: String? {
    switch self {
    case let .nonLocalFile(purpose, fileName):
      return "\(label(purpose, fileName))必须是本机图片文件。"
    case let .inaccessible(purpose, fileName):
      return "无法读取\(label(purpose, fileName))，请检查文件是否已移动或权限是否允许访问。"
    case let .symbolicLink(purpose, fileName):
      return "\(label(purpose, fileName))是符号链接，请直接选择原始图片文件。"
    case let .notRegularFile(purpose, fileName):
      return "\(label(purpose, fileName))不是可用的普通文件。"
    case let .emptyFile(purpose, fileName):
      return "\(label(purpose, fileName))大小为 0 字节，图片文件不能为空。"
    case let .fileTooLarge(purpose, fileName, byteCount, limit):
      return "\(label(purpose, fileName))大小为 \(byteCount) 字节，单张图片不能超过 \(limit) 字节（50 MB）。"
    case let .unsupportedFormat(purpose, fileName, detectedFormat):
      let actual = detectedFormat.map { "实际格式为 \($0)，" } ?? "无法识别实际格式，"
      return "\(label(purpose, fileName))\(actual)仅支持 PNG、JPEG、WebP、HEIC 和 TIFF。"
    case let .invalidDimensions(purpose, fileName):
      return "\(label(purpose, fileName))没有可用的像素尺寸。"
    case let .dimensionsTooLarge(purpose, fileName, width, height, limit):
      return "\(label(purpose, fileName))尺寸为 \(width) × \(height) px，宽和高均不能超过 \(limit) px。"
    case let .tooManyPixels(purpose, fileName, width, height, pixelCount, limit):
      return "\(label(purpose, fileName))尺寸为 \(width) × \(height) px，共 \(pixelCount) 像素，不能超过 \(limit) 像素（5000 万）。"
    case let .decodeFailed(purpose, fileName):
      return "\(label(purpose, fileName))无法完整解码，文件可能已损坏或内容不完整。"
    }
  }

  private func label(_ purpose: String, _ fileName: String) -> String {
    let normalizedPurpose = purpose.trimmingCharacters(in: .whitespacesAndNewlines)
    let prefix = normalizedPurpose.isEmpty ? "图片" : normalizedPurpose
    return "\(prefix)「\(fileName)」"
  }
}

enum ThemeImageValidator {
  static let maximumSourceBytes: Int64 = 50 * 1024 * 1024
  static let maximumDimension: Int64 = 16_384
  static let maximumPixelCount: Int64 = 50_000_000

  static func validate(_ url: URL, purpose: String) throws -> ThemeImageInspection {
    let fileName = url.lastPathComponent.isEmpty ? "未命名文件" : url.lastPathComponent
    guard url.isFileURL else {
      throw ThemeImageValidationError.nonLocalFile(purpose: purpose, fileName: fileName)
    }

    var fileInfo = stat()
    guard lstat(url.path, &fileInfo) == 0 else {
      throw ThemeImageValidationError.inaccessible(purpose: purpose, fileName: fileName)
    }
    let fileType = fileInfo.st_mode & S_IFMT
    if fileType == S_IFLNK {
      throw ThemeImageValidationError.symbolicLink(purpose: purpose, fileName: fileName)
    }
    guard fileType == S_IFREG else {
      throw ThemeImageValidationError.notRegularFile(purpose: purpose, fileName: fileName)
    }

    let inspectedByteCount = Int64(fileInfo.st_size)
    guard inspectedByteCount > 0 else {
      throw ThemeImageValidationError.emptyFile(purpose: purpose, fileName: fileName)
    }
    guard inspectedByteCount <= maximumSourceBytes else {
      throw ThemeImageValidationError.fileTooLarge(
        purpose: purpose,
        fileName: fileName,
        byteCount: inspectedByteCount,
        limit: maximumSourceBytes
      )
    }

    let imageData: Data
    do {
      imageData = try Data(contentsOf: url, options: .mappedIfSafe)
    } catch {
      throw ThemeImageValidationError.inaccessible(purpose: purpose, fileName: fileName)
    }
    let byteCount = Int64(imageData.count)
    guard byteCount > 0 else {
      throw ThemeImageValidationError.emptyFile(purpose: purpose, fileName: fileName)
    }
    guard byteCount <= maximumSourceBytes else {
      throw ThemeImageValidationError.fileTooLarge(
        purpose: purpose,
        fileName: fileName,
        byteCount: byteCount,
        limit: maximumSourceBytes
      )
    }

    let source = CGImageSourceCreateIncremental(nil)
    CGImageSourceUpdateData(source, imageData as CFData, true)
    guard CGImageSourceGetCount(source) > 0 else {
      throw ThemeImageValidationError.unsupportedFormat(
        purpose: purpose,
        fileName: fileName,
        detectedFormat: nil
      )
    }

    let sourceType = CGImageSourceGetType(source)
    let sourceUTType = sourceType.flatMap { UTType($0 as String) }
    guard let formatInfo = sourceUTType.flatMap(formatInfo(for:)) else {
      throw ThemeImageValidationError.unsupportedFormat(
        purpose: purpose,
        fileName: fileName,
        detectedFormat: displayName(for: sourceUTType, identifier: sourceType as String?)
      )
    }

    guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
      as? [CFString: Any],
      let widthNumber = properties[kCGImagePropertyPixelWidth] as? NSNumber,
      let heightNumber = properties[kCGImagePropertyPixelHeight] as? NSNumber
    else {
      throw ThemeImageValidationError.invalidDimensions(purpose: purpose, fileName: fileName)
    }
    let width = widthNumber.int64Value
    let height = heightNumber.int64Value
    _ = try validateDimensions(
      width: width,
      height: height,
      purpose: purpose,
      fileName: fileName
    )

    let decodeOptions = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: 1_024,
      kCGImageSourceShouldCacheImmediately: true,
    ] as CFDictionary
    guard let decodedImage = CGImageSourceCreateThumbnailAtIndex(source, 0, decodeOptions),
      decodedImage.width > 0,
      decodedImage.height > 0,
      let decodedData = decodedImage.dataProvider?.data,
      CFDataGetLength(decodedData) > 0,
      CGImageSourceGetStatus(source) == .statusComplete,
      CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
    else {
      throw ThemeImageValidationError.decodeFailed(purpose: purpose, fileName: fileName)
    }

    return ThemeImageInspection(
      format: formatInfo.format,
      width: Int(width),
      height: Int(height),
      byteCount: byteCount,
      canonicalFileExtension: formatInfo.fileExtension,
      mimeType: formatInfo.mimeType
    )
  }

  @discardableResult
  static func validateDimensions(
    width: Int64,
    height: Int64,
    purpose: String,
    fileName: String
  ) throws -> Int64 {
    guard width > 0, height > 0 else {
      throw ThemeImageValidationError.invalidDimensions(purpose: purpose, fileName: fileName)
    }
    guard width <= maximumDimension, height <= maximumDimension else {
      throw ThemeImageValidationError.dimensionsTooLarge(
        purpose: purpose,
        fileName: fileName,
        width: width,
        height: height,
        limit: maximumDimension
      )
    }
    let pixelCount = width * height
    guard pixelCount <= maximumPixelCount else {
      throw ThemeImageValidationError.tooManyPixels(
        purpose: purpose,
        fileName: fileName,
        width: width,
        height: height,
        pixelCount: pixelCount,
        limit: maximumPixelCount
      )
    }
    return pixelCount
  }

  private static func formatInfo(
    for type: UTType
  ) -> (format: ThemeImageFormat, fileExtension: String, mimeType: String)? {
    if type.conforms(to: .png) {
      return (.png, "png", "image/png")
    }
    if type.conforms(to: .jpeg) {
      return (.jpeg, "jpg", "image/jpeg")
    }
    if type.conforms(to: .webP) {
      return (.webp, "webp", "image/webp")
    }
    if type.conforms(to: .heic) {
      return (.heic, "heic", "image/heic")
    }
    if type.conforms(to: .heif) {
      return (.heic, "heif", "image/heif")
    }
    if type.conforms(to: .tiff) {
      return (.tiff, "tiff", "image/tiff")
    }
    return nil
  }

  private static func displayName(for type: UTType?, identifier: String?) -> String? {
    guard let type else { return identifier }
    if type.conforms(to: .gif) { return "GIF" }
    if type.conforms(to: .bmp) { return "BMP" }
    return type.localizedDescription ?? identifier
  }
}
