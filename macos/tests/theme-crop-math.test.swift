import Foundation

private func close(_ left: Double, _ right: Double, accuracy: Double = 0.000_001) -> Bool {
  abs(left - right) <= accuracy
}

@main
struct ThemeCropMathTest {
  static func main() {
    let hero = ThemeCropMath.cover(
      imageWidth: 1600,
      imageHeight: 900,
      containerWidth: 560,
      containerHeight: 100
    )
    precondition(close(hero.renderedWidth, 560))
    precondition(close(hero.renderedHeight, 315))
    precondition(close(hero.overflowX, 0))
    precondition(close(hero.overflowY, 215))

    let origin = hero.origin(for: ThemePreviewFocus(x: 0.25, y: 0.75))
    precondition(close(origin.x, 0))
    precondition(close(origin.y, -161.25))

    let square = ThemeCropMath.cover(
      imageWidth: 2000,
      imageHeight: 1000,
      containerWidth: 1000,
      containerHeight: 1000
    )
    let dragged = square.translatedFocus(
      from: ThemePreviewFocus(x: 0.5, y: 0.9),
      translationX: 250,
      translationY: 400
    )
    precondition(dragged == ThemePreviewFocus(x: 0.25, y: 0.9))

    let clamped = square.translatedFocus(
      from: ThemePreviewFocus(x: 0.9, y: 0.5),
      translationX: -800,
      translationY: 0
    )
    precondition(clamped == ThemePreviewFocus(x: 1, y: 0.5))
    precondition(ThemeCropMath.clamp(.nan) == 0.5)

    let background = ThemeCropMath.cover(
      imageWidth: 1920,
      imageHeight: 1200,
      containerWidth: 800,
      containerHeight: 500
    )
    precondition(close(background.renderedWidth, 800))
    precondition(close(background.renderedHeight, 500))
    let unchanged = background.translatedFocus(
      from: ThemePreviewFocus(x: 0.2, y: 0.8),
      translationX: 120,
      translationY: -90
    )
    precondition(unchanged == ThemePreviewFocus(x: 0.2, y: 0.8))

    let zoomed = ThemeCropMath.cover(
      imageWidth: 1920,
      imageHeight: 1200,
      containerWidth: 800,
      containerHeight: 500,
      zoom: 2
    )
    precondition(close(zoomed.renderedWidth, 1600))
    precondition(close(zoomed.renderedHeight, 1000))
    precondition(close(zoomed.overflowX, 800))
    precondition(close(zoomed.overflowY, 500))
    let zoomedOrigin = zoomed.origin(for: ThemePreviewFocus(x: 0.25, y: 0.75))
    precondition(close(zoomedOrigin.x, -200))
    precondition(close(zoomedOrigin.y, -375))
    let zoomedDrag = zoomed.translatedFocus(
      from: ThemePreviewFocus(x: 0.5, y: 0.5),
      translationX: 80,
      translationY: -50
    )
    precondition(zoomedDrag == ThemePreviewFocus(x: 0.4, y: 0.6))

    let minimumZoom = ThemeCropMath.cover(
      imageWidth: 1920,
      imageHeight: 1200,
      containerWidth: 800,
      containerHeight: 500,
      zoom: 0.25
    )
    precondition(close(minimumZoom.renderedWidth, 800))
    precondition(close(minimumZoom.renderedHeight, 500))

    let maximumZoom = ThemeCropMath.cover(
      imageWidth: 1920,
      imageHeight: 1200,
      containerWidth: 800,
      containerHeight: 500,
      zoom: 8
    )
    precondition(close(maximumZoom.renderedWidth, 2400))
    precondition(close(maximumZoom.renderedHeight, 1500))

    let invalidZoom = ThemeCropMath.cover(
      imageWidth: 1920,
      imageHeight: 1200,
      containerWidth: 800,
      containerHeight: 500,
      zoom: .nan
    )
    precondition(close(invalidZoom.renderedWidth, 800))
    precondition(close(invalidZoom.renderedHeight, 500))
    precondition(ThemeCropMath.clampZoom(0) == 1)
    precondition(ThemeCropMath.clampZoom(4) == 3)
    precondition(ThemeCropMath.clampZoom(.infinity) == 1)

    let portrait = ThemeCropMath.cover(
      imageWidth: 1200,
      imageHeight: 1920,
      containerWidth: 800,
      containerHeight: 500
    )
    precondition(close(portrait.renderedWidth, 800))
    precondition(close(portrait.renderedHeight, 1280))
    let portraitOrigin = portrait.origin(for: ThemePreviewFocus(x: 0.15, y: 0.75))
    precondition(close(portraitOrigin.x, 0))
    precondition(close(portraitOrigin.y, -585))

    let invalid = ThemeCropMath.cover(
      imageWidth: 0,
      imageHeight: 0,
      containerWidth: 320,
      containerHeight: 180
    )
    precondition(invalid.renderedWidth == 320 && invalid.renderedHeight == 180)
    print("PASS: theme crop math keeps cover positioning and zoom normalized and clamped.")
  }
}
