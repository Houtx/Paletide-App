import AppKit
import CoreGraphics
import Foundation

@main
struct ThemeCompositionRendererTest {
  static func main() throws {
    let fileManager = FileManager.default
    let root = fileManager.temporaryDirectory
      .appendingPathComponent("paletide-composition-renderer-\(UUID().uuidString)", isDirectory: true)
    let output = root.appendingPathComponent("output", isDirectory: true)
    try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? fileManager.removeItem(at: root) }

    let sourceURL = root.appendingPathComponent("source.png")
    try makeSourceImage().write(to: sourceURL, options: .atomic)
    let jpegURL = root.appendingPathComponent("source.jpe")
    let sourceImage = try loadCGImage(sourceURL)
    guard let jpegData = NSBitmapImageRep(cgImage: sourceImage).representation(
      using: .jpeg,
      properties: [.compressionFactor: 0.9]
    ) else { throw TestError.missingValue }
    try jpegData.write(to: jpegURL, options: .atomic)
    let jpegDraft = ThemeCompositionDraft.newTheme(
      template: .blank,
      taskBackgroundURL: jpegURL,
      suggestedName: "JPEG content"
    )
    let jpegPreview = try ThemeCompositionRenderer().previewTaskImage(
      for: jpegDraft,
      maximumPixelSize: 320
    )
    precondition(jpegPreview.width == 320 && jpegPreview.height == 200)
    let croppedSource = ThemeCompositionRenderer.croppedImage(
      sourceImage,
      crop: ThemeLayerCrop(x: 0.1, y: 0.05, width: 0.8, height: 0.9)
    )
    precondition(croppedSource.width == 256)
    precondition(croppedSource.height == 216)
    var draft = ThemeCompositionDraft.newTheme(
      template: .blank,
      taskBackgroundURL: sourceURL,
      suggestedName: "Renderer"
    )
    draft.palette = ThemePalette(
      mode: .custom,
      colors: ThemePalettePreset.aurora.colors(for: .dark),
      persistenceMode: .custom
    )
    draft.taskBackground.focusX = 0.72
    draft.taskBackground.focusY = 0.34
    draft.taskBackground.zoom = 1.25
    draft.taskBackground.effects = ThemeArtworkEffects(
      opacity: 0.92,
      brightness: 1.08,
      saturation: 1.2,
      blur: 1,
      scrim: 0.12
    )
    precondition(draft.composition.add(.shape(
      .rectangle,
      region: .taskBackground,
      fill: "#FF00CC",
      wide: ThemeLayerGeometry(x: 0.05, y: 0.05, width: 0.15, height: 0.15)
    )))
    precondition(draft.composition.add(.text(
      "TASK LAYERS",
      region: .taskBackground,
      color: "#FFFFFF",
      font: .rounded,
      fontSize: 0.055,
      wide: ThemeLayerGeometry(x: 0.58, y: 0.08, width: 0.32, height: 0.12)
    )))
    precondition(draft.composition.add(.image(
      assetURL: sourceURL,
      region: .taskBackground,
      wide: ThemeLayerGeometry(x: 0.70, y: 0.34, width: 0.18, height: 0.26)
    )))
    precondition(draft.composition.add(ThemeLayer(
      type: .shape,
      region: .homeBackground,
      wide: ThemeLayerGeometry(),
      shape: .rectangle,
      fill: "#11114B"
    )))
    precondition(draft.composition.add(ThemeLayer(
      type: .image,
      region: .homeHero,
      wide: ThemeLayerGeometry(
        x: 0.48,
        y: -0.05,
        width: 0.54,
        height: 1.15,
        rotation: 2,
        crop: ThemeLayerCrop(x: 0.1, y: 0.05, width: 0.8, height: 0.9)
      ),
      compact: ThemeLayerGeometry(
        x: 0.42,
        y: 0,
        width: 0.64,
        height: 1,
        crop: ThemeLayerCrop(x: 0.15, y: 0.05, width: 0.7, height: 0.9)
      ),
      opacity: 0.9,
      blend: .screen,
      shadow: 0.5,
      asset: sourceURL.path
    )))
    precondition(draft.composition.add(.text(
      "CREATE BRILLIANTLY",
      region: .homeHero,
      color: "#FFFFFF",
      font: .rounded,
      fontSize: 0.08,
      wide: ThemeLayerGeometry(x: 0.06, y: 0.36, width: 0.55, height: 0.25)
    )))
    precondition(draft.composition.add(.shape(
      .ellipse,
      region: .homeHeaderBadge,
      fill: "#FF4FD8",
      stroke: "#FFFFFF",
      strokeWidth: 0.006,
      wide: ThemeLayerGeometry(x: 0.42, y: 0.15, width: 0.16, height: 0.7),
      compact: ThemeLayerGeometry(x: 0.38, y: 0.12, width: 0.24, height: 0.75)
    )))
    precondition(draft.composition.add(.shape(
      .line,
      region: .composerCornerDecal,
      stroke: "#62E7FF",
      strokeWidth: 0.012,
      wide: ThemeLayerGeometry(x: 0.08, y: 0.45, width: 0.84, height: 0.1)
    )))
    precondition(draft.composition.add(.image(
      assetURL: sourceURL,
      region: .suggestionCards,
      isBackground: true
    )))
    precondition(draft.composition.add(.shape(
      .rectangle,
      region: .composer,
      fill: "#2D3A6B",
      wide: ThemeLayerGeometry(x: 0.05, y: 0.08, width: 0.9, height: 0.84)
    )))
    precondition(draft.composition.add(ThemeLayer(
      type: .image,
      region: .sidebar,
      wide: ThemeLayerGeometry(),
      compact: ThemeLayerGeometry(hidden: true),
      isBackground: true,
      asset: sourceURL.path
    )))

    let renderer = ThemeCompositionRenderer()
    let preview = try renderer.previewImage(
      for: draft,
      variant: .compact,
      region: .homeHero,
      maximumPixelSize: 700
    )
    precondition(preview.width == 700)
    precondition(preview.height == 263)
    assertPreviewProjectionParity()
    assertTemplateDefaultsAreCoverSafe()
    assertScaledMetricsPreserveExportAppearance()
    assertTransparentLayersAreNotRenderable()

    var cancellationChecks = 0
    do {
      _ = try ThemeCompositionRenderer().previewImage(
        for: draft,
        variant: .wide,
        region: .homeHero,
        cancellationCheck: {
          cancellationChecks += 1
          if cancellationChecks == 4 { throw CancellationError() }
        }
      )
      preconditionFailure("Cancelled previews must stop inside the renderer.")
    } catch is CancellationError {
      precondition(cancellationChecks == 4)
    }

    let result = try renderer.render(draft: draft, outputDirectoryURL: output)
    try assertImage(result.wide.homeBackgroundURL, width: 2560, height: 1440, extension: "jpg")
    try assertImage(result.wide.homeHeroURL, width: 2560, height: 640, extension: "jpg")
    try assertImage(result.compact.homeBackgroundURL, width: 1600, height: 1200, extension: "jpg")
    try assertImage(result.compact.homeHeroURL, width: 1600, height: 600, extension: "jpg")
    try assertImage(result.taskBackgroundURL, width: 1920, height: 1200, extension: "jpg")
    try assertImage(
      try unwrap(result.wide.suggestionCardsURL),
      width: 1440,
      height: 320,
      extension: "jpg"
    )
    try assertImage(
      try unwrap(result.compact.suggestionCardsURL),
      width: 960,
      height: 300,
      extension: "jpg"
    )
    try assertImage(try unwrap(result.wide.composerURL), width: 1600, height: 360, extension: "jpg")
    try assertImage(try unwrap(result.compact.composerURL), width: 1080, height: 360, extension: "jpg")
    try assertImage(try unwrap(result.wide.sidebarURL), width: 520, height: 1440, extension: "jpg")
    precondition(result.compact.sidebarURL == nil)

    let taskPreview = try renderer.previewTaskImage(for: draft, maximumPixelSize: 1920)
    let taskExport = try loadCGImage(result.taskBackgroundURL)
    precondition(taskPreview.width == taskExport.width)
    precondition(taskPreview.height == taskExport.height)
    let taskLayerPixel = try pixel(atX: 192, y: 150, in: taskPreview)
    precondition(taskLayerPixel[0] > 220 && taskLayerPixel[1] < 30 && taskLayerPixel[2] > 160)
    let taskBasePreview = try renderer.previewTaskImage(
      for: draft,
      includeLayers: false,
      maximumPixelSize: 1920
    )
    let taskBasePixel = try pixel(atX: 192, y: 150, in: taskBasePreview)
    precondition(taskBasePixel != taskLayerPixel)
    var hiddenTaskBackgroundDraft = draft
    hiddenTaskBackgroundDraft.taskMode = .off
    hiddenTaskBackgroundDraft.composition.taskBackgroundHidden = true
    let hiddenTaskPreview = try renderer.previewTaskImage(
      for: hiddenTaskBackgroundDraft,
      maximumPixelSize: 1920
    )
    let hiddenTaskLayerPixel = try pixel(atX: 192, y: 150, in: hiddenTaskPreview)
    precondition(
      zip(hiddenTaskLayerPixel, taskLayerPixel).allSatisfy { abs(Int($0) - Int($1)) <= 1 },
      "Hiding only the source task background must retain task-page layers."
    )
    let hiddenTaskBasePreview = try renderer.previewTaskImage(
      for: hiddenTaskBackgroundDraft,
      includeLayers: false,
      maximumPixelSize: 1920
    )
    let hiddenTaskBasePixel = try pixel(atX: 192, y: 150, in: hiddenTaskBasePreview)
    precondition(hiddenTaskBasePixel != hiddenTaskLayerPixel,
      "The hidden task background must not suppress the independent task-page layer pass.")
    let taskTextLayer = try unwrap(draft.composition.layers.first {
      $0.region == .taskBackground && $0.type == .text
    })
    let taskTextPreview = try unwrap(try renderer.previewTextLayer(
      taskTextLayer,
      geometry: taskTextLayer.wide,
      referenceCanvasSize: ThemeCompositionRenderer.taskBackgroundSize,
      outputCanvasSize: ThemeCompositionRenderer.taskBackgroundSize
    ))
    precondition(taskTextPreview.width == 614 && taskTextPreview.height == 144)
    let textPixelCount = try nonTransparentPixelCount(in: taskTextPreview)
    precondition(textPixelCount > 100)
    var hiddenTaskTextGeometry = taskTextLayer.wide
    hiddenTaskTextGeometry.hidden = true
    let hiddenTaskTextPreview = try renderer.previewTextLayer(
      taskTextLayer,
      geometry: hiddenTaskTextGeometry,
      referenceCanvasSize: ThemeCompositionRenderer.taskBackgroundSize,
      outputCanvasSize: ThemeCompositionRenderer.taskBackgroundSize
    )
    precondition(hiddenTaskTextPreview == nil)
    for point in [(100, 100), (960, 600), (1_800, 1_100)] {
      let previewPixel = try pixel(atX: point.0, y: point.1, in: taskPreview)
      let exportPixel = try pixel(atX: point.0, y: point.1, in: taskExport)
      precondition(zip(previewPixel, exportPixel).allSatisfy { abs(Int($0) - Int($1)) <= 16 })
    }

    let wideBadgeURL = try unwrap(result.wide.homeHeaderBadgeURL)
    let compactBadgeURL = try unwrap(result.compact.homeHeaderBadgeURL)
    let decalURL = try unwrap(result.wide.composerCornerDecalURL)
    try assertImage(wideBadgeURL, width: 2560, height: 320, extension: "png")
    try assertImage(compactBadgeURL, width: 1600, height: 300, extension: "png")
    try assertImage(decalURL, width: 800, height: 600, extension: "png")
    let badgeCornerAlpha = try cornerAlpha(at: wideBadgeURL)
    let decalCornerAlpha = try cornerAlpha(at: decalURL)
    precondition(badgeCornerAlpha == 0)
    precondition(decalCornerAlpha == 0)

    let encodedFiles = try fileManager.contentsOfDirectory(
      at: output,
      includingPropertiesForKeys: [.fileSizeKey],
      options: [.skipsHiddenFiles]
    )
    let totalBytes = try encodedFiles.reduce(0) { partial, url in
      partial + (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)
    }
    precondition(totalBytes > 0 && totalBytes <= ThemeCompositionRenderer.maximumTotalOutputBytes)

    var invalid = draft
    _ = invalid.composition.add(ThemeLayer(
      type: .image,
      region: .homeHero,
      asset: root.appendingPathComponent("missing.png").path
    ))
    do {
      _ = try renderer.previewImage(for: invalid, variant: .wide, region: .homeHero)
      preconditionFailure("Missing assets must fail rendering.")
    } catch ThemeCompositionRendererError.unsafeAsset {
      // A nonexistent URL is intentionally rejected before decoding.
    } catch ThemeCompositionRendererError.missingAsset {
      // Relative missing paths use the explicit missing-asset error.
    } catch ThemeImageValidationError.inaccessible {
      // Absolute missing paths are rejected by the shared image validator.
    }

    print("PASS: composition renderer shares preview/export geometry and preserves transparent outputs.")
  }

  private static func makeSourceImage() throws -> Data {
    let width = 320
    let height = 240
    guard let context = CGContext(
      data: nil,
      width: width,
      height: height,
      bitsPerComponent: 8,
      bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { throw TestError.missingValue }
    context.setFillColor(CGColor(red: 0.04, green: 0.08, blue: 0.3, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    context.setFillColor(CGColor(red: 0.9, green: 0.1, blue: 0.55, alpha: 0.82))
    context.fillEllipse(in: CGRect(x: 120, y: 25, width: 180, height: 190))
    guard let image = context.makeImage(),
      let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { throw TestError.missingValue }
    return data
  }

  private static func assertPreviewProjectionParity() {
    let geometry = ThemeLayerGeometry(x: 0.08, y: 0.28, width: 0.42, height: 0.24)
    let wide = ThemeCompositionRenderer.previewProjection(
      for: .wide,
      region: .homeHero,
      in: CGRect(x: 0, y: 0, width: 600, height: 180)
    )
    assertClose(wide.canvasRect.minX, -60)
    assertClose(wide.canvasRect.minY, 0)
    assertClose(wide.canvasRect.width, 720)
    assertClose(wide.canvasRect.height, 180)
    let wideFrame = wide.frame(for: geometry)
    assertClose(wideFrame.minX, -2.4)
    assertClose(wideFrame.minY, 50.4)
    assertClose(wideFrame.width, 302.4)
    assertClose(wideFrame.height, 43.2)
    let wideDelta = wide.normalizedDelta(CGSize(width: 72, height: 18))
    assertClose(wideDelta.x, 0.1)
    assertClose(wideDelta.y, 0.1)

    let compact = ThemeCompositionRenderer.previewProjection(
      for: .compact,
      region: .homeHero,
      in: CGRect(x: 10, y: 20, width: 480, height: 200)
    )
    assertClose(compact.canvasRect.minX, -16.666_666_7)
    assertClose(compact.canvasRect.minY, 20)
    assertClose(compact.canvasRect.width, 533.333_333_3)
    assertClose(compact.canvasRect.height, 200)

    for variant in ThemeLayoutVariant.allCases {
      precondition(ThemeCompositionRenderer.canvasSize(for: variant, region: .taskBackground)
        == ThemeCompositionRenderer.taskBackgroundSize)
      for region in ThemeLayerRegion.allCases {
        let destination = CGRect(x: 7, y: 11, width: 617, height: 203)
        let projection = ThemeCompositionRenderer.previewProjection(
          for: variant,
          region: region,
          in: destination
        )
        if region.supportsTransparency {
          precondition(projection.canvasRect.width <= destination.width + 0.001)
          precondition(projection.canvasRect.height <= destination.height + 0.001)
        } else {
          precondition(projection.canvasRect.width + 0.001 >= destination.width)
          precondition(projection.canvasRect.height + 0.001 >= destination.height)
        }
        let frame = projection.frame(for: geometry)
        precondition(frame.width > 0 && frame.height > 0)
      }
    }
  }

  private static func assertTemplateDefaultsAreCoverSafe() {
    let destinations: [ThemeLayoutVariant: CGRect] = [
      .wide: CGRect(x: 0, y: 0, width: 600, height: 194),
      .compact: CGRect(x: 0, y: 0, width: 480, height: 212),
    ]
    for template in [
      ThemeCompositionTemplate.portraitPoster,
      .neonStage,
      .paperJournal,
    ] {
      let composition = ThemeComposition.skeleton(template)
      let guardedLayers = composition.layers.filter {
        $0.region == .homeHero && ($0.type == .text || template == .paperJournal)
      }
      for variant in ThemeLayoutVariant.allCases {
        let destination = destinations[variant]!
        let projection = ThemeCompositionRenderer.previewProjection(
          for: variant,
          region: .homeHero,
          in: destination
        )
        for layer in guardedLayers {
          let geometry = variant == .wide ? layer.wide : layer.compact
          let frame = projection.frame(for: geometry)
          precondition(frame.minX >= destination.minX - 0.5)
          precondition(frame.maxX <= destination.maxX + 0.5)
        }
      }
    }
  }

  private static func assertScaledMetricsPreserveExportAppearance() {
    let natural = CGSize(width: 2560, height: 640)
    let preview = CGSize(width: 1200, height: 300)
    assertClose(ThemeCompositionRenderer.scaledRenderMetric(
      6.4,
      minimum: 8,
      referenceSize: natural,
      outputSize: preview
    ), 3.75)
    assertClose(ThemeCompositionRenderer.scaledRenderMetric(
      0,
      minimum: 1,
      referenceSize: natural,
      outputSize: preview
    ), 0.46875)
  }

  private static func assertTransparentLayersAreNotRenderable() {
    let transparent = ThemeComposition(template: .blank, layers: [
      ThemeLayer(
        type: .shape,
        region: .suggestionCards,
        opacity: 0,
        shape: .rectangle,
        fill: "#FFFFFF"
      ),
    ])
    precondition(!ThemeCompositionRenderer.hasRenderableLayers(
      in: transparent,
      variant: .wide,
      region: .suggestionCards
    ))
    var visible = transparent
    visible.layers[0].opacity = 0.01
    precondition(ThemeCompositionRenderer.hasRenderableLayers(
      in: visible,
      variant: .wide,
      region: .suggestionCards
    ))
  }

  private static func assertClose(_ actual: CGFloat, _ expected: CGFloat) {
    precondition(abs(actual - expected) <= 0.001, "Expected \(expected), got \(actual)")
  }

  private static func assertImage(
    _ url: URL,
    width: Int,
    height: Int,
    extension expectedExtension: String
  ) throws {
    precondition(url.pathExtension == expectedExtension)
    guard let image = NSImage(contentsOf: url) else { throw TestError.missingValue }
    var rect = NSRect(origin: .zero, size: image.size)
    guard let cgImage = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) else {
      throw TestError.missingValue
    }
    precondition(cgImage.width == width)
    precondition(cgImage.height == height)
    let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
    precondition(size > 0 && size <= ThemeCompositionRenderer.maximumOutputBytes)
  }

  private static func cornerAlpha(at url: URL) throws -> UInt8 {
    let cgImage = try loadCGImage(url)
    guard let corner = cgImage.cropping(to: CGRect(x: 0, y: 0, width: 1, height: 1)),
      let context = CGContext(
        data: nil,
        width: 1,
        height: 1,
        bitsPerComponent: 8,
        bytesPerRow: 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      ),
      let data = context.data
    else { throw TestError.missingValue }
    context.draw(corner, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    return data.assumingMemoryBound(to: UInt8.self)[3]
  }

  private static func loadCGImage(_ url: URL) throws -> CGImage {
    guard let image = NSImage(contentsOf: url) else { throw TestError.missingValue }
    var rect = NSRect(origin: .zero, size: image.size)
    guard let cgImage = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) else {
      throw TestError.missingValue
    }
    return cgImage
  }

  private static func pixel(atX x: Int, y: Int, in image: CGImage) throws -> [UInt8] {
    guard let sample = image.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)),
      let context = CGContext(
        data: nil,
        width: 1,
        height: 1,
        bitsPerComponent: 8,
        bytesPerRow: 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      ),
      let data = context.data
    else { throw TestError.missingValue }
    context.draw(sample, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    let bytes = data.assumingMemoryBound(to: UInt8.self)
    return Array(UnsafeBufferPointer(start: bytes, count: 4))
  }

  private static func nonTransparentPixelCount(in image: CGImage) throws -> Int {
    guard let context = CGContext(
      data: nil,
      width: image.width,
      height: image.height,
      bitsPerComponent: 8,
      bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ), let data = context.data else { throw TestError.missingValue }
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let bytes = data.assumingMemoryBound(to: UInt8.self)
    let pixelCount = image.width * image.height
    return (0..<pixelCount).reduce(into: 0) { count, index in
      if bytes[index * 4 + 3] > 0 { count += 1 }
    }
  }

  private static func unwrap<T>(_ value: T?) throws -> T {
    guard let value else { throw TestError.missingValue }
    return value
  }

  private enum TestError: Error { case missingValue }
}
