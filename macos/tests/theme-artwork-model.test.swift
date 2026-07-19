import Foundation

@main
struct ThemeArtworkModelTest {
  static func main() throws {
    let decoder = JSONDecoder()
    let legacy = try decoder.decode(ThemeMetadata.self, from: Data("""
      {
        "schemaVersion": 1,
        "id": "legacy",
        "name": "Legacy",
        "image": "background.jpg",
        "art": { "focusX": 0.2, "focusY": 0.8 }
      }
      """.utf8))
    for role in ThemeArtworkRole.allCases {
      let artwork = legacy.artwork(for: role)
      precondition(artwork.image == "background.jpg")
      precondition(artwork.focusX == 0.2 && artwork.focusY == 0.8)
      precondition(artwork.zoom == 1)
    }

    let modern = try decoder.decode(ThemeMetadata.self, from: Data("""
      {
        "schemaVersion": 1,
        "id": "modern",
        "name": "Modern",
        "image": "fallback.jpg",
        "artworks": {
          "homeHero": { "image": "home-hero.jpg", "focusX": 0.8, "focusY": 0.3, "zoom": 1.75 },
          "homeBackground": { "image": "home-background.jpg", "focusX": 0.4, "focusY": 0.6, "zoom": 9 },
          "taskBackground": { "image": "task-background.jpg" }
        }
      }
      """.utf8))
    precondition(modern.artwork(for: .homeHero).image == "home-hero.jpg")
    precondition(modern.artwork(for: .homeHero).focusX == 0.8)
    precondition(modern.artwork(for: .homeHero).zoom == 1.75)
    precondition(modern.artwork(for: .homeBackground).image == "home-background.jpg")
    precondition(modern.artwork(for: .homeBackground).zoom == 3)
    precondition(modern.artwork(for: .taskBackground).image == "task-background.jpg")
    precondition(modern.artwork(for: .taskBackground).focusX == nil)
    precondition(modern.artwork(for: .taskBackground).zoom == 1)

    let partial = try decoder.decode(ThemeMetadata.self, from: Data("""
      {
        "schemaVersion": 1,
        "id": "partial",
        "name": "Partial",
        "image": "fallback.png",
        "art": { "focusX": 0.25, "focusY": 0.75, "zoom": 1.4 },
        "artworks": {
          "homeHero": { "image": "hero.png" }
        }
      }
      """.utf8))
    precondition(partial.artwork(for: .homeHero).image == "hero.png")
    precondition(partial.artwork(for: .homeHero).focusX == 0.25)
    precondition(partial.artwork(for: .homeHero).focusY == 0.75)
    precondition(partial.artwork(for: .homeHero).zoom == 1.4)
    precondition(partial.artwork(for: .homeBackground).image == "fallback.png")
    precondition(partial.artwork(for: .homeBackground).focusX == 0.25)
    precondition(partial.artwork(for: .homeBackground).zoom == 1.4)
    precondition(partial.artwork(for: .taskBackground).image == "fallback.png")
    precondition(partial.artwork(for: .taskBackground).focusY == 0.75)
    precondition(partial.artwork(for: .taskBackground).zoom == 1.4)

    let root = URL(fileURLWithPath: "/tmp/paletide-artwork-test")
    let imports = ThemeImportArtworks(
      homeHero: ThemeImportArtwork(
        imageURL: root.appendingPathComponent("hero.jpg"),
        focusX: 0.1,
        focusY: 0.2,
        zoom: 0.5
      ),
      homeBackground: ThemeImportArtwork(imageURL: root.appendingPathComponent("home.jpg"), focusX: nil, focusY: nil),
      taskBackground: ThemeImportArtwork(
        imageURL: root.appendingPathComponent("task.jpg"),
        focusX: 0.7,
        focusY: 0.9,
        zoom: 3.5
      )
    )
    precondition(imports.artwork(for: .homeHero).imageURL.lastPathComponent == "hero.jpg")
    precondition(imports.artwork(for: .homeHero).zoom == 1)
    precondition(imports.artwork(for: .homeBackground).focusX == nil)
    precondition(imports.artwork(for: .homeBackground).zoom == 1)
    precondition(imports.artwork(for: .taskBackground).focusY == 0.9)
    precondition(imports.artwork(for: .taskBackground).zoom == 3)

    let fileArguments = Set(ThemeArtworkRole.allCases.map(\.fileArgument))
    let xArguments = Set(ThemeArtworkRole.allCases.map(\.focusXArgument))
    let yArguments = Set(ThemeArtworkRole.allCases.map(\.focusYArgument))
    let zoomArguments = Set(ThemeArtworkRole.allCases.map(\.zoomArgument))
    precondition(fileArguments == ["--home-hero-file", "--home-background-file", "--task-background-file"])
    precondition(xArguments == ["--home-hero-focus-x", "--home-background-focus-x", "--task-background-focus-x"])
    precondition(yArguments == ["--home-hero-focus-y", "--home-background-focus-y", "--task-background-focus-y"])
    precondition(zoomArguments == ["--home-hero-zoom", "--home-background-zoom", "--task-background-zoom"])
    precondition(ThemeArtworkRole.homeHero.previewAspectRatio == 5.6)
    precondition(ThemeArtworkRole.homeBackground.previewAspectRatio == 1.6)
    precondition(ThemeArtworkRole.taskBackground.previewAspectRatio == 1.6)

    let automatic = ThemeImportArtwork(
      imageURL: root.appendingPathComponent("automatic.jpg"),
      automaticFocus: true,
      manualFocus: ThemePreviewFocus(x: 0.5, y: 0.5),
      analyzedFocus: ThemePreviewFocus(x: 0.73, y: 0.41),
      zoom: 1.65
    )
    precondition(automatic.focusX == 0.73 && automatic.focusY == 0.41)
    precondition(automatic.commandLineArguments(for: .homeBackground) == [
      "--home-background-file", "/tmp/paletide-artwork-test/automatic.jpg",
      "--home-background-focus-x", "0.7300",
      "--home-background-focus-y", "0.4100",
      "--home-background-zoom", "1.6500",
    ])

    let manual = ThemeImportArtwork(
      imageURL: root.appendingPathComponent("manual.jpg"),
      automaticFocus: false,
      manualFocus: ThemePreviewFocus(x: 0.18, y: 0.86),
      analyzedFocus: ThemePreviewFocus(x: 0.73, y: 0.41),
      zoom: .infinity
    )
    precondition(manual.focusX == 0.18 && manual.focusY == 0.86)
    precondition(manual.zoom == 1)
    precondition(ThemeArtworkZoom.clamp(0) == 1)
    precondition(ThemeArtworkZoom.clamp(2.25) == 2.25)
    precondition(ThemeArtworkZoom.clamp(4) == 3)
    precondition(ThemeArtworkZoom.clamp(.nan) == 1)
    print("PASS: three-slot theme metadata keeps legacy themes and per-role zoom compatible.")
  }
}
