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
      "preset-romantic-rose", "custom-owned", "custom-older",
    ])
    let selectedPreset = merged.first { $0.libraryID == "preset-romantic-rose" }
    precondition(selectedPreset?.name == "Bundled original preset")
    precondition(selectedPreset?.directoryURL.standardizedFileURL.path == bundledPreset.path)
    precondition(selectedPreset?.imageURL.lastPathComponent == "home-background.jpg")
    precondition(selectedPreset?.previewFocus == ThemePreviewFocus(x: 0.72, y: 0.44))
    precondition(merged.contains { $0.libraryID == "custom-owned" })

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
}
