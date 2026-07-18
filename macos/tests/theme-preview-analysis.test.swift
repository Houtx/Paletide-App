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
    print("PASS: Swift preview analysis follows the runtime safe-area heuristic.")
  }
}
