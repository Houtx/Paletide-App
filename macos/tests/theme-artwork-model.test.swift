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

    let partialStudio = try decoder.decode(ThemeMetadata.self, from: Data("""
      {
        "schemaVersion": 1,
        "id": "partial-studio",
        "name": "Partial Studio",
        "image": "background.jpg",
        "appearance": "dark",
        "colors": {
          "accent": "#abc",
          "line": "rgba(12, 34, 56, .25)"
        },
        "effects": {
          "surface": { "opacity": 0.64 },
          "motion": { "mode": "subtle" }
        },
        "artworks": {
          "homeHero": {
            "image": "background.jpg",
            "effects": { "opacity": 0.7 }
          }
        }
      }
      """.utf8))
    let partialColors = try XCTUnwrap(partialStudio.colors).resolved(for: .dark)
    precondition(partialColors.accent == "#AABBCC")
    precondition(partialColors.line == "#0C2238")
    precondition(partialColors.panel == ThemeColors.defaults(for: .dark).panel)
    precondition(partialStudio.effects?.surface.opacity == 0.64)
    precondition(partialStudio.effects?.surface.material == .glass)
    precondition(partialStudio.effects?.motion.mode == .subtle)
    precondition(partialStudio.effects?.motion.intensity == 0.5)
    precondition(partialStudio.artwork(for: .homeHero).effects?.opacity == 0.7)
    precondition(partialStudio.artwork(for: .homeHero).effects?.brightness == nil)
    precondition(
      partialStudio.artwork(for: .homeHero).effects?
        .resolved(fallback: partialStudio.effects?.artwork ?? .legacy).brightness == 1
    )

    let bounded = ThemeArtworkEffects(
      opacity: 5,
      brightness: .nan,
      saturation: -1,
      blur: 99,
      scrim: .infinity
    ).normalized
    precondition(bounded.opacity == 1)
    precondition(bounded.brightness == 1)
    precondition(bounded.saturation == 0)
    precondition(bounded.blur == 16)
    precondition(bounded.scrim == 0)
    precondition(ThemeEffectsPreset.classic.effects == nil)

    var editor = ThemeEditorDraft.newTheme(
      imageURL: root.appendingPathComponent("studio.jpg"),
      suggestedName: "主题工作室"
    )
    let analyzed: [ThemeArtworkRole: ThemePreviewFocus] = [
      .homeHero: ThemePreviewFocus(x: 0.81, y: 0.27),
      .homeBackground: ThemePreviewFocus(x: 0.62, y: 0.44),
      .taskBackground: ThemePreviewFocus(x: 0.35, y: 0.71),
    ]
    let focused = editor.resolvingAutomaticFocus(analyzed)
    precondition(focused.artworks.homeHero.focusX == 0.81)
    precondition(focused.artworks.homeHero.focusY == 0.27)
    precondition(focused.artworks.taskBackground.focusY == 0.71)

    editor.effects = nil
    editor.effectsMode = .classic
    editor.palette = .automatic(for: .light)
    let createRequest = ThemeOptionsRequest(origin: .create, draft: editor, apply: false)
    let createJSON = try JSONSerialization.jsonObject(
      with: JSONEncoder().encode(createRequest)
    ) as! [String: Any]
    precondition(createJSON["schemaVersion"] as? Int == 1)
    precondition(createJSON["operation"] as? String == "create")
    precondition(createJSON["libraryID"] == nil)
    precondition(createJSON["apply"] as? Bool == false)
    precondition(createJSON["colors"] == nil)
    precondition(createJSON["effects"] == nil)
    precondition(createJSON["colorsMode"] as? String == "auto")
    precondition(createJSON["effectsMode"] as? String == "classic")

    editor.palette = ThemePalette(
      mode: .custom,
      colors: partialColors,
      persistenceMode: .custom
    )
    editor.effects = ThemeEffectsPreset.neon.effects
    editor.effectsMode = .custom
    let duplicateRequest = ThemeOptionsRequest(
      origin: .duplicate(sourceLibraryID: "custom-source"),
      draft: editor.resolvingAutomaticFocus(analyzed),
      apply: true
    )
    let duplicateJSON = try JSONSerialization.jsonObject(
      with: JSONEncoder().encode(duplicateRequest)
    ) as! [String: Any]
    precondition(duplicateJSON["operation"] as? String == "duplicate")
    precondition(duplicateJSON["libraryID"] as? String == "custom-source")
    precondition(duplicateJSON["colorsMode"] as? String == "custom")
    precondition(duplicateJSON["effectsMode"] as? String == "custom")
    precondition((duplicateJSON["colors"] as? [String: Any])?.count == 10)
    precondition((duplicateJSON["effects"] as? [String: Any])?["motion"] != nil)
    let requestArtworks = duplicateJSON["artworks"] as! [String: [String: Any]]
    precondition(requestArtworks["homeHero"]?["focusX"] as? Double == 0.81)
    precondition(requestArtworks["homeHero"]?["image"] as? String == "/tmp/paletide-artwork-test/studio.jpg")

    var inherited = editor
    inherited.palette.persistenceMode = .inherit
    inherited.palette.sourceColors = partialStudio.colors
    inherited.effectsMode = .inherit
    inherited.artworks.homeHero.effects = .legacy
    let updateJSON = try JSONSerialization.jsonObject(
      with: JSONEncoder().encode(ThemeOptionsRequest(
        origin: .edit(libraryID: "custom-existing"),
        draft: inherited,
        apply: false
      ))
    ) as! [String: Any]
    precondition(updateJSON["colorsMode"] as? String == "inherit")
    precondition(updateJSON["effectsMode"] as? String == "inherit")
    precondition(updateJSON["colors"] == nil)
    precondition(updateJSON["effects"] == nil)
    let inheritedArtworks = updateJSON["artworks"] as! [String: [String: Any]]
    precondition(inheritedArtworks["homeHero"]?["effects"] == nil)

    let presetCreateJSON = try JSONSerialization.jsonObject(
      with: JSONEncoder().encode(ThemeOptionsRequest(
        origin: .duplicate(sourceLibraryID: "preset-romantic-rose"),
        draft: inherited,
        apply: false
      ))
    ) as! [String: Any]
    precondition(presetCreateJSON["operation"] as? String == "create")
    precondition(presetCreateJSON["libraryID"] == nil)
    precondition(presetCreateJSON["colorsMode"] as? String == "inherit")
    let rawPresetColors = presetCreateJSON["colors"] as! [String: Any]
    precondition(rawPresetColors.count == 2)
    precondition(rawPresetColors["accent"] as? String == "#abc")
    precondition(rawPresetColors["line"] as? String == "rgba(12, 34, 56, .25)")
    let presetArtworks = presetCreateJSON["artworks"] as! [String: [String: Any]]
    precondition(presetArtworks["homeHero"]?["effects"] != nil)

    let contrast = ThemeContrastAssessment(colors: ThemeColors.defaults(for: .light))
    precondition(contrast.passes)

    let originalDate = Date(timeIntervalSince1970: 100)
    let saveBaseline = ThemeSaveBaseline(
      libraryIDs: ["custom-existing"],
      modifiedAtByLibraryID: ["custom-existing": originalDate]
    )
    precondition(saveBaseline.savedLibraryID(
      after: ["custom-existing": originalDate],
      origin: .edit(libraryID: "custom-existing")
    ) == nil)
    precondition(saveBaseline.savedLibraryID(
      after: ["custom-existing": Date(timeIntervalSince1970: 101)],
      origin: .edit(libraryID: "custom-existing")
    ) == "custom-existing")
    precondition(saveBaseline.savedLibraryID(
      after: [
        "custom-existing": originalDate,
        "custom-newer": Date(timeIntervalSince1970: 103),
        "custom-older": Date(timeIntervalSince1970: 102),
      ],
      origin: .create
    ) == "custom-newer")
    print("PASS: three-slot theme metadata keeps legacy themes and per-role zoom compatible.")
  }

  private static func XCTUnwrap<T>(_ value: T?) throws -> T {
    guard let value else { throw CocoaError(.coderValueNotFound) }
    return value
  }
}
