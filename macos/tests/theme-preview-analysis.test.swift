import AppKit
import Foundation

private func makeInformationFixture(quietSide: ThemeSafeArea) -> CGImage {
  let width = 96
  let height = 64
  let bytesPerRow = width * 4
  var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
  for y in 0..<height {
    for x in 0..<width {
      let offset = y * bytesPerRow + x * 4
      let isQuiet = quietSide == .left ? x < width / 2 : x >= width / 2
      let value: UInt8 = isQuiet ? 128 : ((x + y) % 2 == 0 ? 24 : 232)
      pixels[offset] = value
      pixels[offset + 1] = isQuiet ? value : 255 - value
      pixels[offset + 2] = isQuiet ? value : UInt8((x * 17 + y * 11) % 256)
      pixels[offset + 3] = 255
    }
  }

  let provider = CGDataProvider(data: Data(pixels) as CFData)!
  return CGImage(
    width: width,
    height: height,
    bitsPerComponent: 8,
    bitsPerPixel: 32,
    bytesPerRow: bytesPerRow,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
      .union(.byteOrder32Big),
    provider: provider,
    decode: nil,
    shouldInterpolate: false,
    intent: .defaultIntent
  )!
}

private func makeSolidFixture(red: UInt8, green: UInt8, blue: UInt8) -> CGImage {
  let width = 32
  let height = 24
  let pixel = [red, green, blue, UInt8(255)]
  let pixels = Data(Array(repeating: pixel, count: width * height).flatMap { $0 })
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

@main
struct ThemePreviewAnalysisTest {
  static func main() {
    let left = analyzeThemePreviewImage(makeInformationFixture(quietSide: .left))
    precondition(left?.safeArea == .left, "A quiet left side should reserve content on the left.")
    let right = analyzeThemePreviewImage(makeInformationFixture(quietSide: .right))
    precondition(right?.safeArea == .right, "A quiet right side should reserve content on the right.")
    for result in [left, right].compactMap({ $0 }) {
      precondition((0.12...0.88).contains(result.focusX))
      precondition((0.18...0.82).contains(result.focusY))
    }
    let coral = analyzeThemePreviewImage(makeSolidFixture(red: 220, green: 60, blue: 80))
    precondition(abs((coral?.accentRGB?.red ?? 0) - 220) < 0.01)
    precondition(abs((coral?.accentRGB?.green ?? 0) - 60) < 0.01)
    precondition(abs((coral?.accentRGB?.blue ?? 0) - 80) < 0.01)
    precondition(ThemeAdaptivePalette.colors(sample: coral?.accentRGB, appearance: .light).accent == "#B62133")
    precondition(ThemeAdaptivePalette.colors(sample: coral?.accentRGB, appearance: .dark).accent == "#E56C7B")
    print("PASS: Swift preview analysis follows the runtime safe-area heuristic.")
  }
}
