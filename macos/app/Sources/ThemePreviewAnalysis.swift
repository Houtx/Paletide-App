import AppKit
import Foundation
import ImageIO

struct ThemeImagePreviewAnalysis {
  let safeArea: ThemeSafeArea
  let focusX: Double
  let focusY: Double
  var accentRGB: ThemeAccentRGB? = nil
}

struct ThemeImagePreviewAsset {
  let image: NSImage
  let analysis: ThemeImagePreviewAnalysis
}

func themeImageAspectRatio(at url: URL) -> Double? {
  guard let source = CGImageSourceCreateWithURL(url as CFURL, [
    kCGImageSourceShouldCache: false,
  ] as CFDictionary),
    CGImageSourceGetCount(source) > 0,
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
    let widthNumber = properties[kCGImagePropertyPixelWidth] as? NSNumber,
    let heightNumber = properties[kCGImagePropertyPixelHeight] as? NSNumber
  else { return nil }

  var width = widthNumber.doubleValue
  var height = heightNumber.doubleValue
  let orientation = (properties[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
  if [5, 6, 7, 8].contains(orientation) { swap(&width, &height) }
  guard width > 0, height > 0 else { return nil }
  return width / height
}

func loadThemeImagePreviewAsset(at url: URL) async -> ThemeImagePreviewAsset? {
  await withCheckedContinuation { continuation in
    DispatchQueue.global(qos: .userInitiated).async {
      guard let source = CGImageSourceCreateWithURL(url as CFURL, [
        kCGImageSourceShouldCache: false,
      ] as CFDictionary),
        let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: 1200,
          kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary)
      else {
        continuation.resume(returning: nil)
        return
      }

      let image = NSImage(cgImage: cgImage, size: .zero)
      let analysis = analyzeThemePreviewImage(cgImage) ?? ThemeImagePreviewAnalysis(
        safeArea: .center,
        focusX: 0.5,
        focusY: 0.5
      )
      continuation.resume(returning: ThemeImagePreviewAsset(image: image, analysis: analysis))
    }
  }
}

private struct ThemePreviewPixelSample {
  let light: Double
  let saturation: Double
}

private struct ThemePreviewAccentBin {
  var weight = 0.0
  var red = 0.0
  var green = 0.0
  var blue = 0.0
}

func analyzeThemePreviewImage(_ image: CGImage) -> ThemeImagePreviewAnalysis? {
  let ratio = Double(image.width) / Double(image.height)
  guard ratio.isFinite, ratio > 0 else { return nil }

  let maxDimension = 96.0
  let width = max(16, Int((ratio >= 1 ? maxDimension : maxDimension * ratio).rounded()))
  let height = max(16, Int((ratio >= 1 ? maxDimension / ratio : maxDimension).rounded()))
  let bytesPerRow = width * 4
  var pixels = [UInt8](repeating: 0, count: height * bytesPerRow)
  let rendered = pixels.withUnsafeMutableBytes { buffer -> Bool in
    guard let context = CGContext(
      data: buffer.baseAddress,
      width: width,
      height: height,
      bitsPerComponent: 8,
      bytesPerRow: bytesPerRow,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    ) else { return false }
    context.interpolationQuality = .medium
    context.translateBy(x: 0, y: CGFloat(height))
    context.scaleBy(x: 1, y: -1)
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return true
  }
  guard rendered else { return nil }

  var samples = [ThemePreviewPixelSample?](repeating: nil, count: width * height)
  var accentBins = [ThemePreviewAccentBin](repeating: ThemePreviewAccentBin(), count: 24)
  var lightTotal = 0.0
  var sampleCount = 0
  for y in 0..<height {
    for x in 0..<width {
      let offset = y * bytesPerRow + x * 4
      let alpha = Double(pixels[offset + 3])
      if alpha < 32 { continue }
      let unpremultiply = 255.0 / alpha
      let red = min(255, Double(pixels[offset]) * unpremultiply)
      let green = min(255, Double(pixels[offset + 1]) * unpremultiply)
      let blue = min(255, Double(pixels[offset + 2]) * unpremultiply)
      let light = (0.2126 * red + 0.7152 * green + 0.0722 * blue) / 255
      let hsl = rgbToHSL(red: red, green: green, blue: blue)
      samples[y * width + x] = ThemePreviewPixelSample(light: light, saturation: hsl.saturation)
      lightTotal += light
      sampleCount += 1
      if hsl.saturation >= 0.16, hsl.lightness >= 0.16, hsl.lightness <= 0.86 {
        let index = min(23, Int(floor(hsl.hue / 15)))
        let weight = hsl.saturation * (1 - abs(hsl.lightness - 0.52) * 0.85)
        accentBins[index].weight += weight
        accentBins[index].red += red * weight
        accentBins[index].green += green * weight
        accentBins[index].blue += blue * weight
      }
    }
  }
  guard sampleCount > 0 else { return nil }

  func information(from start: Int, to end: Int) -> Double {
    var total = 0.0
    var totalSquared = 0.0
    var edges = 0.0
    var edgeCount = 0
    var count = 0
    for y in 0..<height {
      for x in start..<end {
        guard let sample = samples[y * width + x] else { continue }
        total += sample.light
        totalSquared += sample.light * sample.light
        count += 1
        if x > start, let previous = samples[y * width + x - 1] {
          edges += abs(sample.light - previous.light)
          edgeCount += 1
        }
        if y > 0, let above = samples[(y - 1) * width + x] {
          edges += abs(sample.light - above.light)
          edgeCount += 1
        }
      }
    }
    let mean = count > 0 ? total / Double(count) : 0
    let variance = count > 0 ? max(0, totalSquared / Double(count) - mean * mean) : 1
    let averageEdge = edgeCount > 0 ? edges / Double(edgeCount) : 1
    return sqrt(variance) * 0.58 + averageEdge * 0.42
  }

  let zoneWidth = max(1, Int(floor(Double(width) * 0.38)))
  let leftInformation = information(from: 0, to: zoneWidth)
  let rightInformation = information(from: width - zoneWidth, to: width)
  let safeArea: ThemeSafeArea
  if leftInformation < rightInformation * 0.86 {
    safeArea = .left
  } else if rightInformation < leftInformation * 0.86 {
    safeArea = .right
  } else {
    safeArea = .center
  }

  let brightness = lightTotal / Double(sampleCount)
  var saliencyTotal = 0.0
  var saliencyX = 0.0
  var saliencyY = 0.0
  for y in 0..<height {
    for x in 0..<width {
      guard let sample = samples[y * width + x] else { continue }
      let previous = x > 0 ? samples[y * width + x - 1] : nil
      let above = y > 0 ? samples[(y - 1) * width + x] : nil
      let edge = (previous.map { abs(sample.light - $0.light) } ?? 0)
        + (above.map { abs(sample.light - $0.light) } ?? 0)
      let weight = 0.01 + abs(sample.light - brightness) * 0.48
        + sample.saturation * 0.34 + edge * 0.28
      saliencyTotal += weight
      saliencyX += (Double(x) + 0.5) / Double(width) * weight
      saliencyY += (Double(y) + 0.5) / Double(height) * weight
    }
  }

  var focusX = saliencyTotal > 0 ? saliencyX / saliencyTotal : 0.5
  var focusY = saliencyTotal > 0 ? saliencyY / saliencyTotal : 0.5
  if safeArea == .left { focusX = max(0.64, focusX) }
  if safeArea == .right { focusX = min(0.36, focusX) }
  focusX = min(0.88, max(0.12, focusX))
  focusY = min(0.82, max(0.18, focusY))
  let accentBin = accentBins.max { $0.weight < $1.weight }
  let accentRGB = accentBin.flatMap { bin -> ThemeAccentRGB? in
    guard bin.weight > 0 else { return nil }
    return ThemeAccentRGB(
      red: bin.red / bin.weight,
      green: bin.green / bin.weight,
      blue: bin.blue / bin.weight
    )
  }
  return ThemeImagePreviewAnalysis(
    safeArea: safeArea,
    focusX: focusX,
    focusY: focusY,
    accentRGB: accentRGB
  )
}

private func rgbToHSL(
  red: Double,
  green: Double,
  blue: Double
) -> (hue: Double, saturation: Double, lightness: Double) {
  let r = red / 255
  let g = green / 255
  let b = blue / 255
  let maximum = max(r, max(g, b))
  let minimum = min(r, min(g, b))
  let delta = maximum - minimum
  let lightness = (maximum + minimum) / 2
  guard delta > 0 else { return (0, 0, lightness) }
  let saturation = lightness > 0.5
    ? delta / (2 - maximum - minimum)
    : delta / (maximum + minimum)
  let hue: Double
  if maximum == r {
    hue = (g - b) / delta + (g < b ? 6 : 0)
  } else if maximum == g {
    hue = (b - r) / delta + 2
  } else {
    hue = (r - g) / delta + 4
  }
  return (hue * 60, saturation, lightness)
}
