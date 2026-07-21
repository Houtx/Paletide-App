import Foundation

@main
struct ThemeLibraryMergeTests {
  static func main() throws {
    let fileManager = FileManager.default
    let root = fileManager.temporaryDirectory
      .appendingPathComponent("paletide-theme-library-\(UUID().uuidString)", isDirectory: true)
    defer { try? fileManager.removeItem(at: root) }

    let bundledEngine = root.appendingPathComponent("bundled-engine", isDirectory: true)
    let installedEngine = root.appendingPathComponent("installed-engine", isDirectory: true)
    let stateRoot = root.appendingPathComponent("state", isDirectory: true)
    let bundledPresets = bundledEngine.appendingPathComponent("presets", isDirectory: true)
    let localThemes = stateRoot.appendingPathComponent("themes", isDirectory: true)
    try fileManager.createDirectory(at: bundledPresets, withIntermediateDirectories: true)
    try fileManager.createDirectory(at: localThemes, withIntermediateDirectories: true)

    try writeTheme(
      id: "preset-romantic-rose",
      name: "Stale local preset",
      to: localThemes,
      modifiedAt: Date(timeIntervalSince1970: 100)
    )
    try writeTheme(
      id: "custom-owned",
      name: "Owned custom theme",
      to: localThemes,
      modifiedAt: Date(timeIntervalSince1970: 300)
    )
    try writeTheme(
      id: "custom-older",
      name: "Older custom theme",
      to: localThemes,
      modifiedAt: Date(timeIntervalSince1970: 200)
    )
    try writeCompositionTheme(
      id: "custom-designer",
      to: localThemes,
      modifiedAt: Date(timeIntervalSince1970: 250)
    )
    try writeCompositionTheme(
      id: "custom-missing-source",
      to: localThemes,
      modifiedAt: Date(timeIntervalSince1970: 190),
      corruption: .missingSource
    )
    try writeCompositionTheme(
      id: "custom-missing-kind",
      to: localThemes,
      modifiedAt: Date(timeIntervalSince1970: 180),
      corruption: .missingKind
    )
    try writeCompositionTheme(
      id: "custom-escaping-layer",
      to: localThemes,
      modifiedAt: Date(timeIntervalSince1970: 170),
      corruption: .escapingLayer
    )
    try writeCompositionTheme(
      id: "custom-symlink-layer",
      to: localThemes,
      modifiedAt: Date(timeIntervalSince1970: 160),
      corruption: .symlinkLayer
    )
    try writeCompositionTheme(
      id: "custom-escaping-component-artwork",
      to: localThemes,
      modifiedAt: Date(timeIntervalSince1970: 150),
      corruption: .escapingComponentArtwork
    )
    let bundledPreset = try writeTheme(
      id: "preset-romantic-rose",
      name: "Bundled original preset",
      to: bundledPresets,
      modifiedAt: Date(timeIntervalSince1970: 50),
      layered: true
    )

    let controller = EngineController(
      bundledEngineURL: bundledEngine,
      installedEngineURL: installedEngine,
      stateRootURL: stateRoot
    )
    let merged = controller.themes()
    precondition(merged.map(\.libraryID) == [
      "preset-romantic-rose", "custom-owned", "custom-designer", "custom-older",
    ])
    let selectedPreset = merged.first { $0.libraryID == "preset-romantic-rose" }
    precondition(selectedPreset?.name == "Bundled original preset")
    precondition(selectedPreset?.directoryURL.standardizedFileURL.path == bundledPreset.path)
    precondition(selectedPreset?.imageURL.lastPathComponent == "home-background.jpg")
    precondition(selectedPreset?.previewFocus == ThemePreviewFocus(x: 0.72, y: 0.44))
    precondition(merged.contains { $0.libraryID == "custom-owned" })
    precondition(merged.contains { $0.libraryID == "custom-designer" })
    precondition(!merged.contains { $0.libraryID == "custom-missing-source" })
    precondition(!merged.contains { $0.libraryID == "custom-missing-kind" })
    precondition(!merged.contains { $0.libraryID == "custom-escaping-layer" })
    precondition(!merged.contains { $0.libraryID == "custom-symlink-layer" })
    precondition(!merged.contains { $0.libraryID == "custom-escaping-component-artwork" })

    try fileManager.removeItem(at: bundledPreset.appendingPathComponent("background.jpg"))
    let fallback = controller.themes()
      .first { $0.libraryID == "preset-romantic-rose" }
    precondition(fallback?.name == "Stale local preset")
    precondition(
      fallback?.directoryURL.deletingLastPathComponent().standardizedFileURL.path == localThemes.path
    )

    print("PASS: bundled presets override stale local copies while custom themes and fallback remain available.")
  }

  @discardableResult
  private static func writeTheme(
    id: String,
    name: String,
    to root: URL,
    modifiedAt: Date,
    layered: Bool = false
  ) throws -> URL {
    let fileManager = FileManager.default
    let directory = root.appendingPathComponent(id, isDirectory: true)
    try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    try Data([0x01]).write(to: directory.appendingPathComponent("background.jpg"))
    let metadata: String
    if layered {
      try Data([0x02]).write(to: directory.appendingPathComponent("home-hero.jpg"))
      try Data([0x03]).write(to: directory.appendingPathComponent("home-background.jpg"))
      metadata = """
        {"schemaVersion":1,"id":"\(id)","name":"\(name)","image":"background.jpg","artworks":{"homeHero":{"image":"home-hero.jpg","focusX":0.88,"focusY":0.5},"homeBackground":{"image":"home-background.jpg","focusX":0.72,"focusY":0.44}}}
        """
    } else {
      metadata = """
        {"schemaVersion":1,"id":"\(id)","name":"\(name)","image":"background.jpg"}
        """
    }
    let metadataURL = directory.appendingPathComponent("theme.json")
    try Data(metadata.utf8).write(to: metadataURL)
    try fileManager.setAttributes([.modificationDate: modifiedAt], ofItemAtPath: metadataURL.path)
    return directory
  }

  private enum CompositionCorruption {
    case none
    case missingSource
    case missingKind
    case escapingLayer
    case symlinkLayer
    case escapingComponentArtwork
  }

  private static func writeCompositionTheme(
    id: String,
    to root: URL,
    modifiedAt: Date,
    corruption: CompositionCorruption = .none
  ) throws {
    let fileManager = FileManager.default
    let directory = root.appendingPathComponent(id, isDirectory: true)
    try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    let runtimeName = "art-\(String(repeating: "0", count: 64)).jpg"
    let sourceName = "art-\(String(repeating: "1", count: 64)).png"
    let layerName = "art-\(String(repeating: "2", count: 64)).png"
    let missingName = "art-\(String(repeating: "3", count: 64)).png"
    try Data([0x04]).write(to: directory.appendingPathComponent(runtimeName))
    if corruption != .missingSource {
      try Data([0x05]).write(to: directory.appendingPathComponent(sourceName))
    }
    if corruption == .symlinkLayer {
      let outsideURL = root.deletingLastPathComponent().appendingPathComponent("\(id)-outside.png")
      try Data([0x07]).write(to: outsideURL)
      try fileManager.createSymbolicLink(
        at: directory.appendingPathComponent(layerName),
        withDestinationURL: outsideURL
      )
    } else {
      try Data([0x06]).write(to: directory.appendingPathComponent(layerName))
    }
    let kind = corruption == .missingKind ? "" : #""kind": "composition","#
    let taskSource = corruption == .missingSource ? missingName : sourceName
    let layerAsset = corruption == .escapingLayer ? "../../outside.png" : layerName
    let wideSuggestionCards = corruption == .escapingComponentArtwork
      ? "../../outside.png"
      : runtimeName
    let geometry = #"{"x":0,"y":0,"width":1,"height":1}"#
    let metadata = """
      {
        "schemaVersion": 2,
        \(kind)
        "id": "\(id)",
        "name": "Designer fixture",
        "image": "\(runtimeName)",
        "artworks": {
          "homeHero": { "image": "\(runtimeName)" },
          "homeBackground": { "image": "\(runtimeName)" },
          "taskBackground": { "image": "\(runtimeName)" }
        },
        "variants": {
          "wide": {
            "artworks": {
              "homeHero": { "image": "\(runtimeName)" },
              "homeBackground": { "image": "\(runtimeName)" },
              "suggestionCards": { "image": "\(wideSuggestionCards)" }
            }
          },
          "compact": {
            "artworks": {
              "homeHero": { "image": "\(runtimeName)" },
              "homeBackground": { "image": "\(runtimeName)" }
            }
          }
        },
        "components": {
          "layout": {
            "heroHeight": 360,
            "contentWidth": 1120,
            "outerMargin": 32,
            "cardGap": 16,
            "cardOverlap": 0
          },
          "homeHero": { "surface": {}, "glow": {} },
          "suggestionCards": { "surface": {}, "glow": {} },
          "composer": { "surface": {}, "glow": {} },
          "sidebar": { "surface": {}, "glow": {} }
        },
        "composition": {
          "template": "blank",
          "layers": [{
            "id": "fixture-layer",
            "type": "image",
            "region": "homeHero",
            "asset": "\(layerAsset)",
            "wide": \(geometry),
            "compact": \(geometry)
          }]
        },
        "taskBackground": { "image": "\(taskSource)" }
      }
      """
    let metadataURL = directory.appendingPathComponent("theme.json")
    try Data(metadata.utf8).write(to: metadataURL)
    try fileManager.setAttributes([.modificationDate: modifiedAt], ofItemAtPath: metadataURL.path)
  }
}
