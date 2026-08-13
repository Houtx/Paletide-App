import AppKit
import CoreGraphics
import CoreImage
import Foundation

enum ThemeCompositionRendererError: LocalizedError {
  case invalidCanvas
  case missingAsset(String)
  case unsafeAsset(String)
  case unsupportedAsset(String)
  case unreadableAsset(String)
  case oversizedAsset(String)
  case cannotCreateContext
  case cannotEncode(String)
  case outputTooLarge(String)

  var errorDescription: String? {
    switch self {
    case .invalidCanvas:
      return "构图画布尺寸无效。"
    case .missingAsset(let path):
      return "找不到图层素材：\(path)"
    case .unsafeAsset(let path):
      return "图层素材不在允许的目录内，或者是符号链接：\(path)"
    case .unsupportedAsset(let path):
      return "不支持该图层素材格式：\(path)"
    case .unreadableAsset(let path):
      return "无法解码图层素材：\(path)"
    case .oversizedAsset(let path):
      return "图层素材的文件或像素尺寸超出上限：\(path)"
    case .cannotCreateContext:
      return "无法创建构图画布。"
    case .cannotEncode(let name):
      return "无法编码构图输出：\(name)"
    case .outputTooLarge(let name):
      return "构图输出超出容量上限：\(name)"
    }
  }
}

enum ThemeCompositionPreviewScaleMode {
  case cover
  case contain
}

struct ThemeCompositionPreviewProjection {
  let sourceSize: CGSize
  let destinationRect: CGRect
  let canvasRect: CGRect
  let scale: CGFloat

  init(
    sourceSize: CGSize,
    destinationRect: CGRect,
    mode: ThemeCompositionPreviewScaleMode,
    alignment: CGPoint = CGPoint(x: 0.5, y: 0.5)
  ) {
    self.sourceSize = sourceSize
    self.destinationRect = destinationRect
    guard sourceSize.width.isFinite, sourceSize.height.isFinite,
      destinationRect.width.isFinite, destinationRect.height.isFinite,
      sourceSize.width > 0, sourceSize.height > 0,
      destinationRect.width > 0, destinationRect.height > 0
    else {
      canvasRect = destinationRect
      scale = 1
      return
    }

    let horizontalScale = destinationRect.width / sourceSize.width
    let verticalScale = destinationRect.height / sourceSize.height
    let resolvedScale = mode == .cover
      ? max(horizontalScale, verticalScale)
      : min(horizontalScale, verticalScale)
    let width = sourceSize.width * resolvedScale
    let height = sourceSize.height * resolvedScale
    let anchorX = min(1, max(0, alignment.x))
    let anchorY = min(1, max(0, alignment.y))
    canvasRect = CGRect(
      x: destinationRect.minX + (destinationRect.width - width) * anchorX,
      y: destinationRect.minY + (destinationRect.height - height) * anchorY,
      width: width,
      height: height
    )
    scale = resolvedScale
  }

  func frame(for geometry: ThemeLayerGeometry) -> CGRect {
    CGRect(
      x: canvasRect.minX + canvasRect.width * CGFloat(geometry.x),
      y: canvasRect.minY + canvasRect.height * CGFloat(geometry.y),
      width: canvasRect.width * CGFloat(geometry.width),
      height: canvasRect.height * CGFloat(geometry.height)
    )
  }

  func normalizedDelta(_ delta: CGSize) -> CGPoint {
    CGPoint(
      x: delta.width / max(1, canvasRect.width),
      y: delta.height / max(1, canvasRect.height)
    )
  }
}

final class ThemeCompositionRenderer {
  static let taskBackgroundSize = CGSize(width: 1920, height: 1200)
  static let maximumOutputBytes = 16 * 1024 * 1024
  static let maximumTotalOutputBytes = 32 * 1024 * 1024

  private let fileManager: FileManager
  private let ciContext = CIContext(options: [.cacheIntermediates: false])
  private var imageCache: [URL: CGImage] = [:]

  init(fileManager: FileManager = .default) {
    self.fileManager = fileManager
  }

  static func canvasSize(
    for variant: ThemeLayoutVariant,
    region: ThemeLayerRegion
  ) -> CGSize {
    switch (variant, region) {
    case (_, .taskBackground): return taskBackgroundSize
    case (.wide, .homeBackground): return CGSize(width: 2560, height: 1440)
    case (.wide, .homeHero): return CGSize(width: 2560, height: 640)
    case (.wide, .suggestionCards): return CGSize(width: 1440, height: 320)
    case (.wide, .composer): return CGSize(width: 1600, height: 360)
    case (.wide, .sidebar): return CGSize(width: 520, height: 1440)
    case (.wide, .homeHeaderBadge): return CGSize(width: 2560, height: 320)
    case (.wide, .composerCornerDecal): return CGSize(width: 800, height: 600)
    case (.compact, .homeBackground): return CGSize(width: 1600, height: 1200)
    case (.compact, .homeHero): return CGSize(width: 1600, height: 600)
    case (.compact, .suggestionCards): return CGSize(width: 960, height: 300)
    case (.compact, .composer): return CGSize(width: 1080, height: 360)
    case (.compact, .sidebar): return CGSize(width: 420, height: 1200)
    case (.compact, .homeHeaderBadge): return CGSize(width: 1600, height: 300)
    case (.compact, .composerCornerDecal): return CGSize(width: 640, height: 480)
    }
  }

  static func previewProjection(
    for variant: ThemeLayoutVariant,
    region: ThemeLayerRegion,
    in destinationRect: CGRect
  ) -> ThemeCompositionPreviewProjection {
    let mode: ThemeCompositionPreviewScaleMode = region.supportsTransparency ? .contain : .cover
    let alignment: CGPoint
    switch region {
    case .homeHeaderBadge:
      alignment = CGPoint(x: 1, y: 0.5)
    case .composerCornerDecal:
      alignment = CGPoint(x: 1, y: 1)
    default:
      alignment = CGPoint(x: 0.5, y: 0.5)
    }
    return ThemeCompositionPreviewProjection(
      sourceSize: canvasSize(for: variant, region: region),
      destinationRect: destinationRect,
      mode: mode,
      alignment: alignment
    )
  }

  func previewTaskImage(
    for source: ThemeCompositionDraft,
    assetRootURL: URL? = nil,
    includeLayers: Bool = true,
    maximumPixelSize: CGFloat = 1400,
    cancellationCheck: () throws -> Void = {}
  ) throws -> CGImage {
    let naturalSize = Self.taskBackgroundSize
    let largestDimension = max(naturalSize.width, naturalSize.height)
    let scale = min(1, max(64, maximumPixelSize) / largestDimension)
    return try renderTaskBackground(
      draft: source.normalized,
      size: CGSize(
        width: max(1, (naturalSize.width * scale).rounded()),
        height: max(1, (naturalSize.height * scale).rounded())
      ),
      assetRootURL: assetRootURL,
      includeLayers: includeLayers,
      cancellationCheck: cancellationCheck
    )
  }

  func previewImage(
    for source: ThemeCompositionDraft,
    variant: ThemeLayoutVariant,
    region: ThemeLayerRegion,
    assetRootURL: URL? = nil,
    maximumPixelSize: CGFloat = 1400,
    cancellationCheck: () throws -> Void = {}
  ) throws -> CGImage {
    try cancellationCheck()
    let draft = source.normalized
    let naturalSize = Self.canvasSize(for: variant, region: region)
    let largestDimension = max(naturalSize.width, naturalSize.height)
    let limit = max(64, maximumPixelSize)
    let scale = min(1, limit / largestDimension)
    let previewSize = CGSize(
      width: max(1, (naturalSize.width * scale).rounded()),
      height: max(1, (naturalSize.height * scale).rounded())
    )
    return try renderImage(
      composition: draft.composition,
      colors: draft.palette.colors,
      variant: variant,
      region: region,
      canvasSize: previewSize,
      referenceCanvasSize: naturalSize,
      assetRootURL: assetRootURL,
      cancellationCheck: cancellationCheck
    )
  }

  // The edit canvas uses this same text draw path as the saved composition.
  // Keeping a text layer local makes it cheap to refresh while it is dragged.
  func previewTextLayer(
    _ source: ThemeLayer,
    geometry: ThemeLayerGeometry,
    referenceCanvasSize: CGSize,
    outputCanvasSize: CGSize,
    cancellationCheck: () throws -> Void = {}
  ) throws -> CGImage? {
    try cancellationCheck()
    let layer = source.normalized
    guard layer.type == .text, !geometry.hidden, layer.visible, layer.opacity > 0,
      referenceCanvasSize.width.isFinite, referenceCanvasSize.height.isFinite,
      outputCanvasSize.width.isFinite, outputCanvasSize.height.isFinite,
      referenceCanvasSize.width > 0, referenceCanvasSize.height > 0,
      outputCanvasSize.width > 0, outputCanvasSize.height > 0
    else { return nil }

    let size = CGSize(
      width: max(1, (CGFloat(geometry.width) * outputCanvasSize.width).rounded()),
      height: max(1, (CGFloat(geometry.height) * outputCanvasSize.height).rounded())
    )
    guard let context = makeContext(size: size) else {
      throw ThemeCompositionRendererError.cannotCreateContext
    }
    drawText(
      layer,
      in: CGRect(origin: .zero, size: size),
      referenceCanvasSize: referenceCanvasSize,
      outputCanvasSize: outputCanvasSize,
      context: context
    )
    try cancellationCheck()
    guard let image = context.makeImage() else {
      throw ThemeCompositionRendererError.cannotCreateContext
    }
    return image
  }

  func render(
    draft source: ThemeCompositionDraft,
    assetRootURL: URL? = nil,
    outputDirectoryURL: URL,
    cancellationCheck: () throws -> Void = {}
  ) throws -> ThemeCompositionRenderResult {
    try cancellationCheck()
    let draft = source.normalized
    try fileManager.createDirectory(
      at: outputDirectoryURL,
      withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700]
    )
    var totalBytes = 0

    func write(
      _ image: CGImage,
      name: String,
      format: NSBitmapImageRep.FileType
    ) throws -> URL {
      try cancellationCheck()
      let url = outputDirectoryURL.appendingPathComponent(name)
      let count = try writeImage(
        image,
        to: url,
        format: format,
        cancellationCheck: cancellationCheck
      )
      totalBytes += count
      guard totalBytes <= Self.maximumTotalOutputBytes else {
        throw ThemeCompositionRendererError.outputTooLarge(outputDirectoryURL.lastPathComponent)
      }
      return url
    }

    func renderedVariant(_ variant: ThemeLayoutVariant) throws -> ThemeCompositionRenderedVariant {
      try cancellationCheck()
      let prefix = variant.rawValue
      let background = try renderImage(
        composition: draft.composition,
        colors: draft.palette.colors,
        variant: variant,
        region: .homeBackground,
        canvasSize: Self.canvasSize(for: variant, region: .homeBackground),
        assetRootURL: assetRootURL,
        cancellationCheck: cancellationCheck
      )
      let backgroundURL = try write(
        background,
        name: "\(prefix)-home-background.jpg",
        format: .jpeg
      )
      let hero = try renderImage(
        composition: draft.composition,
        colors: draft.palette.colors,
        variant: variant,
        region: .homeHero,
        canvasSize: Self.canvasSize(for: variant, region: .homeHero),
        assetRootURL: assetRootURL,
        cancellationCheck: cancellationCheck
      )
      let heroURL = try write(hero, name: "\(prefix)-home-hero.jpg", format: .jpeg)

      func decoration(_ region: ThemeLayerRegion, name: String) throws -> URL? {
        guard Self.hasRenderableLayers(
          in: draft.composition,
          variant: variant,
          region: region
        ) else { return nil }
        let image = try renderImage(
          composition: draft.composition,
          colors: draft.palette.colors,
          variant: variant,
          region: region,
          canvasSize: Self.canvasSize(for: variant, region: region),
          assetRootURL: assetRootURL,
          cancellationCheck: cancellationCheck
        )
        return try write(image, name: name, format: .png)
      }

      func componentArtwork(_ region: ThemeLayerRegion, name: String) throws -> URL? {
        guard Self.hasRenderableLayers(
          in: draft.composition,
          variant: variant,
          region: region
        ) else { return nil }
        let image = try renderImage(
          composition: draft.composition,
          colors: draft.palette.colors,
          variant: variant,
          region: region,
          canvasSize: Self.canvasSize(for: variant, region: region),
          assetRootURL: assetRootURL,
          cancellationCheck: cancellationCheck
        )
        return try write(image, name: name, format: .jpeg)
      }

      return ThemeCompositionRenderedVariant(
        homeBackgroundURL: backgroundURL,
        homeHeroURL: heroURL,
        suggestionCardsURL: try componentArtwork(
          .suggestionCards,
          name: "\(prefix)-suggestion-cards.jpg"
        ),
        composerURL: try componentArtwork(.composer, name: "\(prefix)-composer.jpg"),
        sidebarURL: try componentArtwork(.sidebar, name: "\(prefix)-sidebar.jpg"),
        homeHeaderBadgeURL: try decoration(
          .homeHeaderBadge,
          name: "\(prefix)-home-header-badge.png"
        ),
        composerCornerDecalURL: try decoration(
          .composerCornerDecal,
          name: "\(prefix)-composer-corner-decal.png"
        )
      )
    }

    let wide = try renderedVariant(.wide)
    let compact = try renderedVariant(.compact)
    let taskImage = try renderTaskBackground(
      draft: draft,
      size: Self.taskBackgroundSize,
      assetRootURL: assetRootURL,
      includeLayers: true,
      cancellationCheck: cancellationCheck
    )
    let taskURL = try write(taskImage, name: "task-background.jpg", format: .jpeg)
    return ThemeCompositionRenderResult(
      outputDirectoryURL: outputDirectoryURL,
      wide: wide,
      compact: compact,
      taskBackgroundURL: taskURL
    )
  }

  func renderImage(
    composition source: ThemeComposition,
    colors: ThemeColors,
    variant: ThemeLayoutVariant,
    region: ThemeLayerRegion,
    canvasSize: CGSize? = nil,
    referenceCanvasSize: CGSize? = nil,
    assetRootURL: URL? = nil,
    cancellationCheck: () throws -> Void = {}
  ) throws -> CGImage {
    try cancellationCheck()
    let size = canvasSize ?? Self.canvasSize(for: variant, region: region)
    let referenceSize = referenceCanvasSize ?? size
    guard size.width.isFinite, size.height.isFinite, size.width >= 1, size.height >= 1,
      size.width <= 16_384, size.height <= 16_384,
      referenceSize.width.isFinite, referenceSize.height.isFinite,
      referenceSize.width >= 1, referenceSize.height >= 1
    else { throw ThemeCompositionRendererError.invalidCanvas }
    guard let context = makeContext(size: size) else {
      throw ThemeCompositionRendererError.cannotCreateContext
    }
    let colors = colors.normalized
    if !region.supportsTransparency {
      let fill = region == .homeBackground ? colors.background : colors.panel
      context.setFillColor(cgColor(fill, fallback: CGColor(gray: 1, alpha: 1)))
      context.fill(CGRect(origin: .zero, size: size))
    }
    context.interpolationQuality = .high
    let regionLayers = source.normalized.layers.filter { $0.region == region && $0.visible }
    for backgroundPass in [true, false] {
      for layer in regionLayers where layer.isBackground == backgroundPass {
        try cancellationCheck()
        let geometry = variant == .wide ? layer.wide : layer.compact
        guard !geometry.hidden, layer.opacity > 0 else { continue }
        try draw(
          layer: layer,
          geometry: geometry,
          in: context,
          canvasSize: size,
          referenceCanvasSize: referenceSize,
          assetRootURL: assetRootURL,
          cancellationCheck: cancellationCheck
        )
        try cancellationCheck()
      }
    }
    try cancellationCheck()
    guard let image = context.makeImage() else {
      throw ThemeCompositionRendererError.cannotCreateContext
    }
    return image
  }

  private func renderTaskBackground(
    draft: ThemeCompositionDraft,
    size: CGSize,
    assetRootURL: URL?,
    includeLayers: Bool,
    cancellationCheck: () throws -> Void
  ) throws -> CGImage {
    try cancellationCheck()
    guard let context = makeContext(size: size) else {
      throw ThemeCompositionRendererError.cannotCreateContext
    }
    context.setFillColor(cgColor(
      draft.palette.colors.normalized.background,
      fallback: CGColor(gray: 0.96, alpha: 1)
    ))
    context.fill(CGRect(origin: .zero, size: size))
    if draft.composition.taskBackgroundHidden != true {
      let artwork = draft.taskBackground.normalized
      let source = try loadImage(
        at: artwork.imageURL,
        cancellationCheck: cancellationCheck
      )
      let effects = artwork.effects ?? draft.effects?.artwork ?? .legacy
      let processed = try processedImage(
        source,
        effects: effects,
        cancellationCheck: cancellationCheck
      )
      try cancellationCheck()
      let zoom = ThemeArtworkZoom.clamp(artwork.zoom)
      let scale = max(size.width / CGFloat(processed.width), size.height / CGFloat(processed.height)) * zoom
      let renderedWidth = CGFloat(processed.width) * scale
      let renderedHeight = CGFloat(processed.height) * scale
      let focusX = CGFloat(ThemeColorCodec.clampUnit(artwork.focusX))
      let focusY = CGFloat(ThemeColorCodec.clampUnit(artwork.focusY))
      let proposedX = size.width / 2 - renderedWidth * focusX
      let proposedY = size.height / 2 - renderedHeight * (1 - focusY)
      let originX = min(0, max(size.width - renderedWidth, proposedX))
      let originY = min(0, max(size.height - renderedHeight, proposedY))
      context.saveGState()
      context.setAlpha(CGFloat(effects.normalized.opacity))
      context.interpolationQuality = .high
      context.draw(
        processed,
        in: CGRect(x: originX, y: originY, width: renderedWidth, height: renderedHeight)
      )
      context.restoreGState()
      if effects.normalized.scrim > 0 {
        context.setFillColor(CGColor(
          gray: 0,
          alpha: CGFloat(effects.normalized.scrim)
        ))
        context.fill(CGRect(origin: .zero, size: size))
      }
    }
    if includeLayers {
      for layer in draft.composition.layers where layer.region == .taskBackground && layer.visible {
        try cancellationCheck()
        let geometry = layer.wide
        guard !geometry.hidden, layer.opacity > 0 else { continue }
        try draw(
          layer: layer,
          geometry: geometry,
          in: context,
          canvasSize: size,
          referenceCanvasSize: Self.taskBackgroundSize,
          assetRootURL: assetRootURL,
          cancellationCheck: cancellationCheck
        )
      }
    }
    try cancellationCheck()
    guard let image = context.makeImage() else {
      throw ThemeCompositionRendererError.cannotCreateContext
    }
    return image
  }

  private func draw(
    layer: ThemeLayer,
    geometry: ThemeLayerGeometry,
    in context: CGContext,
    canvasSize: CGSize,
    referenceCanvasSize: CGSize,
    assetRootURL: URL?,
    cancellationCheck: () throws -> Void
  ) throws {
    try cancellationCheck()
    let rect = CGRect(
      x: CGFloat(geometry.x) * canvasSize.width,
      y: (1 - CGFloat(geometry.y + geometry.height)) * canvasSize.height,
      width: CGFloat(geometry.width) * canvasSize.width,
      height: CGFloat(geometry.height) * canvasSize.height
    )
    guard rect.width > 0, rect.height > 0 else { return }
    context.saveGState()
    defer { context.restoreGState() }
    context.setAlpha(CGFloat(layer.opacity))
    context.setBlendMode(blendMode(layer.blend))
    if layer.shadow > 0 {
      let factor = min(canvasSize.width, canvasSize.height) / 1000
      context.setShadow(
        offset: CGSize(width: 0, height: -10 * factor * layer.shadow),
        blur: 28 * factor * layer.shadow,
        color: CGColor(gray: 0, alpha: 0.34 * layer.shadow)
      )
    }
    context.translateBy(x: rect.midX, y: rect.midY)
    context.rotate(by: -CGFloat(geometry.rotation) * .pi / 180)
    let localRect = CGRect(x: -rect.width / 2, y: -rect.height / 2, width: rect.width, height: rect.height)
    switch layer.type {
    case .image:
      guard let asset = layer.asset, !asset.isEmpty else {
        throw ThemeCompositionRendererError.missingAsset(layer.id)
      }
      let url = try resolvedAssetURL(asset, rootURL: assetRootURL)
      let image = try loadImage(at: url, cancellationCheck: cancellationCheck)
      try cancellationCheck()
      drawImage(image, crop: geometry.crop, in: localRect, context: context)
    case .text:
      drawText(
        layer,
        in: localRect,
        referenceCanvasSize: referenceCanvasSize,
        outputCanvasSize: canvasSize,
        context: context
      )
    case .shape:
      drawShape(
        layer,
        in: localRect,
        referenceCanvasSize: referenceCanvasSize,
        outputCanvasSize: canvasSize,
        context: context
      )
    }
  }

  private func drawImage(
    _ source: CGImage,
    crop: ThemeLayerCrop?,
    in rect: CGRect,
    context: CGContext
  ) {
    let image = Self.croppedImage(source, crop: crop)
    let scale = max(rect.width / CGFloat(image.width), rect.height / CGFloat(image.height))
    let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
    let drawRect = CGRect(
      x: rect.midX - size.width / 2,
      y: rect.midY - size.height / 2,
      width: size.width,
      height: size.height
    )
    context.clip(to: rect)
    context.draw(image, in: drawRect)
  }

  static func croppedImage(_ source: CGImage, crop: ThemeLayerCrop?) -> CGImage {
    let crop = crop?.normalized ?? ThemeLayerCrop()
    let sourceWidth = CGFloat(source.width)
    let sourceHeight = CGFloat(source.height)
    let tolerance: CGFloat = 0.000_000_1
    let minX = floor(CGFloat(crop.x) * sourceWidth + tolerance)
    let minY = floor((1 - CGFloat(crop.y + crop.height)) * sourceHeight + tolerance)
    let maxX = ceil(CGFloat(crop.x + crop.width) * sourceWidth - tolerance)
    let maxY = ceil((1 - CGFloat(crop.y)) * sourceHeight - tolerance)
    let pixelRect = CGRect(
      x: minX,
      y: minY,
      width: max(1, maxX - minX),
      height: max(1, maxY - minY)
    ).intersection(CGRect(x: 0, y: 0, width: source.width, height: source.height))
    return source.cropping(to: pixelRect) ?? source
  }

  private func drawText(
    _ layer: ThemeLayer,
    in rect: CGRect,
    referenceCanvasSize: CGSize,
    outputCanvasSize: CGSize,
    context: CGContext
  ) {
    let pointSize = Self.scaledRenderMetric(
      CGFloat(layer.fontSize ?? 0.08) * referenceCanvasSize.height,
      minimum: 8,
      referenceSize: referenceCanvasSize,
      outputSize: outputCanvasSize
    )
    let font: NSFont
    switch layer.font ?? .sans {
    case .sans:
      font = NSFont.systemFont(ofSize: pointSize, weight: .semibold)
    case .rounded:
      let descriptor = NSFont.systemFont(ofSize: pointSize, weight: .semibold)
        .fontDescriptor.withDesign(.rounded)
      font = descriptor.flatMap { NSFont(descriptor: $0, size: pointSize) }
        ?? NSFont.systemFont(ofSize: pointSize, weight: .semibold)
    case .serif:
      font = NSFont(name: "New York", size: pointSize)
        ?? NSFont(name: "Times New Roman", size: pointSize)
        ?? NSFont.systemFont(ofSize: pointSize, weight: .medium)
    case .mono:
      font = NSFont.monospacedSystemFont(ofSize: pointSize, weight: .semibold)
    }
    let paragraph = NSMutableParagraphStyle()
    switch layer.alignment ?? .left {
    case .left: paragraph.alignment = .left
    case .center: paragraph.alignment = .center
    case .right: paragraph.alignment = .right
    }
    let text = NSAttributedString(
      string: layer.text ?? "",
      attributes: [
        .font: font,
        .foregroundColor: nsColor(layer.color ?? "#20252B", fallback: .labelColor),
        .paragraphStyle: paragraph,
      ]
    )
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    text.draw(
      with: rect,
      options: [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine]
    )
    NSGraphicsContext.restoreGraphicsState()
  }

  private func drawShape(
    _ layer: ThemeLayer,
    in rect: CGRect,
    referenceCanvasSize: CGSize,
    outputCanvasSize: CGSize,
    context: CGContext
  ) {
    let shape = layer.shape ?? .rectangle
    if let fill = layer.fill, shape != .line {
      context.setFillColor(cgColor(fill, fallback: CGColor(gray: 1, alpha: 1)))
      if shape == .ellipse {
        context.fillEllipse(in: rect)
      } else {
        context.fill(rect)
      }
    }
    guard let stroke = layer.stroke else { return }
    context.setStrokeColor(cgColor(stroke, fallback: CGColor(gray: 0, alpha: 1)))
    context.setLineWidth(Self.scaledRenderMetric(
      CGFloat(layer.strokeWidth ?? 0.01) * min(referenceCanvasSize.width, referenceCanvasSize.height),
      minimum: 1,
      referenceSize: referenceCanvasSize,
      outputSize: outputCanvasSize
    ))
    switch shape {
    case .rectangle:
      context.stroke(rect)
    case .ellipse:
      context.strokeEllipse(in: rect)
    case .line:
      context.move(to: CGPoint(x: rect.minX, y: rect.midY))
      context.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
      context.strokePath()
    }
  }

  static func scaledRenderMetric(
    _ value: CGFloat,
    minimum: CGFloat,
    referenceSize: CGSize,
    outputSize: CGSize
  ) -> CGFloat {
    guard referenceSize.width.isFinite, referenceSize.height.isFinite,
      outputSize.width.isFinite, outputSize.height.isFinite,
      referenceSize.width > 0, referenceSize.height > 0,
      outputSize.width > 0, outputSize.height > 0
    else { return max(0, minimum) }
    let scale = min(
      outputSize.width / referenceSize.width,
      outputSize.height / referenceSize.height
    )
    return max(minimum, value) * scale
  }

  static func hasRenderableLayers(
    in composition: ThemeComposition,
    variant: ThemeLayoutVariant,
    region: ThemeLayerRegion
  ) -> Bool {
    composition.layers.contains { layer in
      guard layer.visible, layer.opacity > 0, layer.region == region else { return false }
      return !(variant == .wide ? layer.wide.hidden : layer.compact.hidden)
    }
  }

  private func resolvedAssetURL(_ asset: String, rootURL: URL?) throws -> URL {
    let url: URL
    if asset.hasPrefix("/") {
      url = URL(fileURLWithPath: asset).standardizedFileURL
    } else {
      guard let rootURL else { throw ThemeCompositionRendererError.missingAsset(asset) }
      let root = rootURL.resolvingSymlinksInPath().standardizedFileURL
      let candidate = root.appendingPathComponent(asset).standardizedFileURL
      let resolved = candidate.resolvingSymlinksInPath().standardizedFileURL
      let prefix = root.path.hasSuffix("/") ? root.path : root.path + "/"
      guard resolved.path.hasPrefix(prefix) else {
        throw ThemeCompositionRendererError.unsafeAsset(asset)
      }
      url = resolved
    }
    return url
  }

  private func loadImage(
    at sourceURL: URL,
    cancellationCheck: () throws -> Void
  ) throws -> CGImage {
    try cancellationCheck()
    let url = sourceURL.standardizedFileURL
    if let cached = imageCache[url] { return cached }
    _ = try ThemeImageValidator.validate(url, purpose: "设计师图层素材")
    try cancellationCheck()
    guard let nsImage = NSImage(contentsOf: url) else {
      throw ThemeCompositionRendererError.unreadableAsset(url.path)
    }
    try cancellationCheck()
    var proposedRect = NSRect(origin: .zero, size: nsImage.size)
    guard let image = nsImage.cgImage(forProposedRect: &proposedRect, context: nil, hints: nil),
      image.width > 0, image.height > 0
    else { throw ThemeCompositionRendererError.unreadableAsset(url.path) }
    try cancellationCheck()
    imageCache[url] = image
    return image
  }

  private func processedImage(
    _ source: CGImage,
    effects: ThemeArtworkEffects,
    cancellationCheck: () throws -> Void
  ) throws -> CGImage {
    try cancellationCheck()
    let effects = effects.normalized
    guard effects.brightness != 1 || effects.saturation != 1 || effects.blur != 0 else {
      return source
    }
    let original = CIImage(cgImage: source)
    var image = original.applyingFilter(
      "CIColorControls",
      parameters: [
        kCIInputBrightnessKey: effects.brightness - 1,
        kCIInputSaturationKey: effects.saturation,
      ]
    )
    if effects.blur > 0 {
      image = image.clampedToExtent().applyingGaussianBlur(sigma: effects.blur).cropped(to: original.extent)
    }
    let result = ciContext.createCGImage(image, from: original.extent) ?? source
    try cancellationCheck()
    return result
  }

  private func makeContext(size: CGSize) -> CGContext? {
    let width = Int(size.width.rounded())
    let height = Int(size.height.rounded())
    guard width > 0, height > 0 else { return nil }
    return CGContext(
      data: nil,
      width: width,
      height: height,
      bitsPerComponent: 8,
      bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )
  }

  private func writeImage(
    _ image: CGImage,
    to url: URL,
    format: NSBitmapImageRep.FileType,
    cancellationCheck: () throws -> Void
  ) throws -> Int {
    try cancellationCheck()
    let representation = NSBitmapImageRep(cgImage: image)
    let properties: [NSBitmapImageRep.PropertyKey: Any] = format == .jpeg
      ? [.compressionFactor: 0.88]
      : [:]
    guard let data = representation.representation(using: format, properties: properties) else {
      throw ThemeCompositionRendererError.cannotEncode(url.lastPathComponent)
    }
    try cancellationCheck()
    guard data.count <= Self.maximumOutputBytes else {
      throw ThemeCompositionRendererError.outputTooLarge(url.lastPathComponent)
    }
    do {
      try data.write(to: url, options: .atomic)
      try cancellationCheck()
      try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    } catch is CancellationError {
      throw CancellationError()
    } catch {
      throw ThemeCompositionRendererError.cannotEncode(url.lastPathComponent)
    }
    return data.count
  }

  private func blendMode(_ mode: ThemeLayerBlendMode) -> CGBlendMode {
    switch mode {
    case .normal: return .normal
    case .multiply: return .multiply
    case .screen: return .screen
    case .overlay: return .overlay
    }
  }

  private func nsColor(_ value: String, fallback: NSColor) -> NSColor {
    guard let components = colorComponents(value) else { return fallback }
    return NSColor(
      srgbRed: components.red,
      green: components.green,
      blue: components.blue,
      alpha: 1
    )
  }

  private func cgColor(_ value: String, fallback: CGColor) -> CGColor {
    nsColor(value, fallback: NSColor(cgColor: fallback) ?? .clear).cgColor
  }

  private func colorComponents(
    _ value: String
  ) -> (red: CGFloat, green: CGFloat, blue: CGFloat)? {
    let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard text.count == 7, text.first == "#", let integer = UInt32(text.dropFirst(), radix: 16) else {
      return nil
    }
    return (
      CGFloat((integer >> 16) & 0xFF) / 255,
      CGFloat((integer >> 8) & 0xFF) / 255,
      CGFloat(integer & 0xFF) / 255
    )
  }
}
