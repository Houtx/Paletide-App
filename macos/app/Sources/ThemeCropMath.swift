import Foundation

struct ThemeCropLayout: Equatable {
  let containerWidth: Double
  let containerHeight: Double
  let renderedWidth: Double
  let renderedHeight: Double

  var overflowX: Double { max(0, renderedWidth - containerWidth) }
  var overflowY: Double { max(0, renderedHeight - containerHeight) }

  func origin(for focus: ThemePreviewFocus) -> ThemePreviewFocus {
    ThemePreviewFocus(
      x: -overflowX * ThemeCropMath.clamp(focus.x),
      y: -overflowY * ThemeCropMath.clamp(focus.y)
    )
  }

  func translatedFocus(
    from focus: ThemePreviewFocus,
    translationX: Double,
    translationY: Double
  ) -> ThemePreviewFocus {
    // Preserve the dormant axis so the saved focal point remains useful when
    // Codex is later resized to an aspect ratio that crops that axis.
    let x = overflowX > 0 ? focus.x - translationX / overflowX : focus.x
    let y = overflowY > 0 ? focus.y - translationY / overflowY : focus.y
    return ThemePreviewFocus(x: ThemeCropMath.clamp(x), y: ThemeCropMath.clamp(y))
  }
}

enum ThemeCropMath {
  static func cover(
    imageWidth: Double,
    imageHeight: Double,
    containerWidth: Double,
    containerHeight: Double,
    zoom: Double = ThemeArtworkZoom.defaultValue
  ) -> ThemeCropLayout {
    guard imageWidth > 0, imageHeight > 0, containerWidth > 0, containerHeight > 0 else {
      return ThemeCropLayout(
        containerWidth: max(0, containerWidth),
        containerHeight: max(0, containerHeight),
        renderedWidth: max(0, containerWidth),
        renderedHeight: max(0, containerHeight)
      )
    }
    let scale = max(containerWidth / imageWidth, containerHeight / imageHeight)
      * clampZoom(zoom)
    return ThemeCropLayout(
      containerWidth: containerWidth,
      containerHeight: containerHeight,
      renderedWidth: imageWidth * scale,
      renderedHeight: imageHeight * scale
    )
  }

  static func clamp(_ value: Double) -> Double {
    min(1, max(0, value.isFinite ? value : 0.5))
  }

  static func clampZoom(_ value: Double) -> Double {
    ThemeArtworkZoom.clamp(value)
  }
}
