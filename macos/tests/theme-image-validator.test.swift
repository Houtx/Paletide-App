import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

private func makeFixtureImage() -> CGImage {
  let width = 2
  let height = 2
  let pixels = Data([
    235, 62, 91, 255, 41, 169, 225, 255,
    251, 190, 48, 255, 54, 193, 113, 255,
  ])
  let provider = CGDataProvider(data: pixels as CFData)!
  return CGImage(
    width: width,
    height: height,
    bitsPerComponent: 8,
    bitsPerPixel: 32,
    bytesPerRow: width * 4,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
      .union(.byteOrder32Big),
    provider: provider,
    decode: nil,
    shouldInterpolate: false,
    intent: .defaultIntent
  )!
}

private func writeImage(_ image: CGImage, to url: URL, type: UTType) {
  guard let destination = CGImageDestinationCreateWithURL(
    url as CFURL,
    type.identifier as CFString,
    1,
    nil
  ) else {
    preconditionFailure("Could not create image fixture destination.")
  }
  let properties: CFDictionary? = type.conforms(to: .jpeg)
    ? [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary
    : nil
  CGImageDestinationAddImage(destination, image, properties)
  precondition(CGImageDestinationFinalize(destination), "Could not write image fixture.")
}

private func appendBigEndian(_ value: UInt32, to data: inout Data) {
  data.append(UInt8((value >> 24) & 0xff))
  data.append(UInt8((value >> 16) & 0xff))
  data.append(UInt8((value >> 8) & 0xff))
  data.append(UInt8(value & 0xff))
}

private func crc32(_ data: Data) -> UInt32 {
  var crc = UInt32.max
  for byte in data {
    crc ^= UInt32(byte)
    for _ in 0..<8 {
      crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xedb8_8320 : crc >> 1
    }
  }
  return crc ^ UInt32.max
}

private func writePNG(
  withDeclaredWidth width: UInt32,
  height: UInt32,
  basedOn templateURL: URL,
  to url: URL
) throws {
  var data = try Data(contentsOf: templateURL)
  precondition(data.count > 33 && String(data: data[12..<16], encoding: .ascii) == "IHDR")
  var dimensions = Data()
  appendBigEndian(width, to: &dimensions)
  appendBigEndian(height, to: &dimensions)
  data.replaceSubrange(16..<24, with: dimensions)
  var headerCRC = Data()
  appendBigEndian(crc32(data[12..<29]), to: &headerCRC)
  data.replaceSubrange(29..<33, with: headerCRC)
  try data.write(to: url)
}

private func expectValidationError(
  at url: URL,
  purpose: String,
  _ verify: (ThemeImageValidationError, String) -> Void
) {
  do {
    _ = try ThemeImageValidator.validate(url, purpose: purpose)
    preconditionFailure("Expected validation to reject \(url.lastPathComponent).")
  } catch let error as ThemeImageValidationError {
    verify(error, error.localizedDescription)
  } catch {
    preconditionFailure("Unexpected error type: \(error)")
  }
}

@main
struct ThemeImageValidatorTest {
  static func main() throws {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("paletide-theme-image-validator-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }

    let fixture = makeFixtureImage()
    let jpegWithPNGName = root.appendingPathComponent("portrait.png")
    writeImage(fixture, to: jpegWithPNGName, type: .jpeg)
    let jpeg = try ThemeImageValidator.validate(jpegWithPNGName, purpose: "首页主视觉")
    precondition(jpeg.format == .jpeg)
    precondition(jpeg.canonicalFileExtension == "jpg")
    precondition(jpeg.mimeType == "image/jpeg")
    precondition(jpeg.width == 2 && jpeg.height == 2)
    precondition(jpeg.byteCount > 0)

    let pngWithJPEGName = root.appendingPathComponent("background.JPEG")
    writeImage(fixture, to: pngWithJPEGName, type: .png)
    let png = try ThemeImageValidator.validate(pngWithJPEGName, purpose: "任务页背景")
    precondition(png.format == .png)
    precondition(png.canonicalFileExtension == "png")
    precondition(png.mimeType == "image/png")

    let linked = root.appendingPathComponent("linked.jpg")
    try FileManager.default.createSymbolicLink(at: linked, withDestinationURL: jpegWithPNGName)
    expectValidationError(at: linked, purpose: "图层图片") { error, message in
      guard case .symbolicLink = error else { preconditionFailure("Expected symlink error.") }
      precondition(message.contains("图层图片") && message.contains("linked.jpg"))
    }

    let empty = root.appendingPathComponent("empty.png")
    precondition(FileManager.default.createFile(atPath: empty.path, contents: Data()))
    expectValidationError(at: empty, purpose: "首页背景") { error, message in
      guard case .emptyFile = error else { preconditionFailure("Expected empty-file error.") }
      precondition(message.contains("首页背景") && message.contains("empty.png"))
      precondition(message.contains("0 字节"))
    }

    let oversized = root.appendingPathComponent("oversized.jpg")
    precondition(FileManager.default.createFile(atPath: oversized.path, contents: Data([0])))
    let oversizedHandle = try FileHandle(forWritingTo: oversized)
    try oversizedHandle.truncate(atOffset: UInt64(ThemeImageValidator.maximumSourceBytes + 1))
    try oversizedHandle.close()
    expectValidationError(at: oversized, purpose: "建议卡背景") { error, message in
      guard case let .fileTooLarge(_, _, actual, limit) = error else {
        preconditionFailure("Expected file-size error.")
      }
      precondition(actual == ThemeImageValidator.maximumSourceBytes + 1)
      precondition(limit == ThemeImageValidator.maximumSourceBytes)
      precondition(message.contains("建议卡背景") && message.contains("oversized.jpg"))
      precondition(message.contains("52428801") && message.contains("52428800"))
    }

    let gif = root.appendingPathComponent("looks-like.png")
    let gifData = Data(base64Encoded: "R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==")!
    try gifData.write(to: gif)
    expectValidationError(at: gif, purpose: "输入区贴图") { error, message in
      guard case let .unsupportedFormat(_, _, detected) = error else {
        preconditionFailure("Expected unsupported-format error.")
      }
      precondition(detected == "GIF")
      precondition(message.contains("输入区贴图") && message.contains("looks-like.png"))
      precondition(message.contains("实际格式为 GIF"))
    }

    let corrupt = root.appendingPathComponent("broken.jpeg")
    try Data("not an image".utf8).write(to: corrupt)
    expectValidationError(at: corrupt, purpose: "侧边栏背景") { _, message in
      precondition(message.contains("侧边栏背景") && message.contains("broken.jpeg"))
    }

    let tooWide = root.appendingPathComponent("too-wide.png")
    try writePNG(
      withDeclaredWidth: 16_385,
      height: 1,
      basedOn: pngWithJPEGName,
      to: tooWide
    )
    expectValidationError(at: tooWide, purpose: "人物图层") { error, message in
      guard case let .dimensionsTooLarge(_, _, width, height, limit) = error else {
        preconditionFailure("Expected dimension error, received \(error).")
      }
      precondition(width == 16_385 && height == 1 && limit == 16_384)
      precondition(message.contains("人物图层") && message.contains("too-wide.png"))
      precondition(message.contains("16385 × 1") && message.contains("16384"))
    }

    let exactPixelLimit = try ThemeImageValidator.validateDimensions(
      width: 10_000,
      height: 5_000,
      purpose: "边界图片",
      fileName: "exact-limit.png"
    )
    precondition(exactPixelLimit == 50_000_000)
    let exactSideLimit = try ThemeImageValidator.validateDimensions(
      width: 16_384,
      height: 1,
      purpose: "边界图片",
      fileName: "exact-side.png"
    )
    precondition(exactSideLimit == 16_384)
    do {
      try ThemeImageValidator.validateDimensions(
        width: 8_000,
        height: 6_251,
        purpose: "任务页背景",
        fileName: "too-many-pixels.png"
      )
      preconditionFailure("Expected pixel-count error.")
    } catch let error as ThemeImageValidationError {
      guard case let .tooManyPixels(_, _, width, height, pixels, limit) = error else {
        preconditionFailure("Expected pixel-count error, received \(error).")
      }
      precondition(width == 8_000 && height == 6_251)
      precondition(pixels == 50_008_000 && limit == 50_000_000)
      let message = error.localizedDescription
      precondition(message.contains("任务页背景") && message.contains("too-many-pixels.png"))
      precondition(message.contains("50008000") && message.contains("50000000"))
    }

    expectValidationError(
      at: URL(string: "https://example.com/remote.png")!,
      purpose: "远程图片"
    ) { error, message in
      guard case .nonLocalFile = error else { preconditionFailure("Expected local-file error.") }
      precondition(message.contains("远程图片") && message.contains("remote.png"))
    }

    print("PASS: Swift image validation identifies file content and reports limits early.")
  }
}
