import Foundation

@main
struct ThemeCompositionModelTest {
  static func main() throws {
    let decoder = JSONDecoder()
    let legacy = try decoder.decode(ThemeMetadata.self, from: Data("""
      {
        "schemaVersion": 1,
        "id": "legacy",
        "name": "Legacy",
        "image": "background.jpg"
      }
      """.utf8))
    precondition(legacy.kind == .standard)
    do {
      _ = try decoder.decode(ThemeMetadata.self, from: Data("""
        {
          "schemaVersion": 2,
          "id": "missing-kind",
          "name": "Missing kind",
          "image": "background.jpg"
        }
        """.utf8))
      preconditionFailure("schemaVersion 2 must explicitly declare kind.")
    } catch DecodingError.keyNotFound {
      // v1 alone retains the legacy missing-kind default.
    }

    let geometry = ThemeLayerGeometry(
      x: -.infinity,
      y: 9,
      width: .nan,
      height: 0,
      rotation: 900,
      crop: ThemeLayerCrop(x: 0.8, y: 0.9, width: 0.8, height: .infinity)
    )
    precondition(geometry.x == 0)
    precondition(geometry.y == 1.5)
    precondition(geometry.width == 1)
    precondition(geometry.height == 0.001)
    precondition(geometry.rotation == 180)
    precondition(geometry.crop?.x == 0.8)
    precondition(abs((geometry.crop?.width ?? 0) - 0.2) < 0.000_001)
    precondition(abs((geometry.crop?.height ?? 0) - 0.1) < 0.000_001)

    let text = ThemeLayer(
      type: .text,
      region: .homeHero,
      wide: ThemeLayerGeometry(x: 0.1, y: 0.2, width: 0.4, height: 0.2),
      asset: "/tmp/not-encoded.png",
      text: "  Hello\nWorld  ",
      color: "#abc",
      fontSize: 2,
      shape: .ellipse,
      fill: "#ffffff"
    )
    precondition(text.compact == text.wide.derived(for: .compact))
    precondition(text.text == "Hello World")
    precondition(text.color == "#AABBCC")
    precondition(text.fontSize == 0.5)
    let textJSON = try jsonObject(text)
    precondition(textJSON["asset"] == nil)
    precondition(textJSON["shape"] == nil)
    precondition(textJSON["fill"] == nil)
    precondition(textJSON["font"] as? String == "sans")
    precondition(textJSON["compact"] != nil)

    let invalidTextBackground = ThemeLayer(
      type: .text,
      region: .homeHero,
      isBackground: true,
      text: "Not a background"
    )
    let invalidDecorationBackground = ThemeLayer(
      type: .image,
      region: .homeHeaderBadge,
      isBackground: true,
      asset: "/tmp/badge.png"
    )
    precondition(!invalidTextBackground.isBackground)
    precondition(!invalidDecorationBackground.isBackground)

    let invalidTaskBackground = ThemeLayer.image(
      assetURL: URL(fileURLWithPath: "/tmp/task-layer.png"),
      region: .taskBackground,
      isBackground: true
    )
    precondition(invalidTaskBackground.region == .taskBackground)
    precondition(!invalidTaskBackground.isBackground)
    precondition(!ThemeLayerRegion.taskBackground.supportsDedicatedBackground)
    precondition(ThemeLayerRegion.taskBackground.requiresVisibleLayerForOutput)
    let taskLayerJSON = try jsonObject(invalidTaskBackground)
    precondition(taskLayerJSON["region"] as? String == "taskBackground")
    precondition(taskLayerJSON["background"] == nil)

    let cardsBackground = ThemeLayer.image(
      assetURL: URL(fileURLWithPath: "/tmp/cards.png"),
      region: .suggestionCards,
      isBackground: true
    )
    let cardsBackgroundJSON = try jsonObject(cardsBackground)
    precondition(cardsBackgroundJSON["background"] as? Bool == true)
    let decodedCardsBackground = try decoder.decode(
      ThemeLayer.self,
      from: JSONEncoder().encode(cardsBackground)
    )
    precondition(decodedCardsBackground.isBackground)
    precondition(decodedCardsBackground.region == .suggestionCards)

    let line = ThemeLayer(
      type: .shape,
      region: .composerCornerDecal,
      shape: .line,
      fill: "#ffffff"
    )
    precondition(line.fill == nil)
    precondition(line.stroke == "#20252B")

    let excessLayers = (0..<14).flatMap { index in
      [
        ThemeLayer(
          id: "image-\(index)",
          type: .image,
          region: .homeBackground,
          asset: "/tmp/image-\(index).png"
        ),
        ThemeLayer(
          id: "shape-\(index)",
          type: .shape,
          region: .homeHero,
          shape: .rectangle,
          fill: "#ffffff"
        ),
      ]
    }
    let boundedComposition = ThemeComposition(template: .blank, layers: excessLayers)
    precondition(boundedComposition.layers.count == 20)
    precondition(Set(boundedComposition.layers.compactMap(\.asset)).count <= 12)
    precondition(boundedComposition.isWithinLimits)

    var replacementLimit = ThemeComposition(template: .blank, layers: [
      .image(
        assetURL: URL(fileURLWithPath: "/tmp/shared.png"),
        region: .homeBackground,
        isBackground: true
      ),
      .image(
        assetURL: URL(fileURLWithPath: "/tmp/shared.png"),
        region: .homeHero
      ),
    ] + (1...11).map { index in
      .image(
        assetURL: URL(fileURLWithPath: "/tmp/limit-\(index).png"),
        region: .homeHero
      )
    })
    precondition(!replacementLimit.setBackground(
      URL(fileURLWithPath: "/tmp/thirteenth.png"),
      for: .homeBackground
    ))
    precondition(replacementLimit.backgroundLayer(for: .homeBackground)?.asset == "/tmp/shared.png")
    precondition(replacementLimit.setBackground(
      URL(fileURLWithPath: "/tmp/limit-1.png"),
      for: .homeBackground
    ))
    precondition(replacementLimit.backgroundLayer(for: .homeBackground)?.asset == "/tmp/limit-1.png")

    precondition(ThemeComposition.skeleton(.blank).layers.isEmpty)
    precondition(!ThemeComposition.skeleton(.portraitPoster).layers.isEmpty)
    precondition(!ThemeComposition.skeleton(.neonStage).layers.isEmpty)
    precondition(!ThemeComposition.skeleton(.paperJournal).layers.isEmpty)
    precondition(ThemeCompositionTemplate.neonStage.defaultThemeName == "霓虹舞台")

    var mutations = ThemeComposition.skeleton(.portraitPoster)
    let originalCount = mutations.layers.count
    let firstID = try unwrap(mutations.layers.first?.id)
    let copiedID = try unwrap(mutations.duplicate(id: firstID))
    precondition(mutations.layers.count == originalCount + 1)
    mutations.move(id: copiedID, to: 0)
    precondition(mutations.layers.first?.id == copiedID)
    mutations.remove(id: copiedID)
    precondition(mutations.layers.count == originalCount)

    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("paletide-composition-model-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    for name in ["background.jpg", "hero.jpg", "task.jpg", "source-task.jpg", "runtime-task.jpg"] {
      try Data([0]).write(to: root.appendingPathComponent(name))
    }
    let standardMetadata = try decoder.decode(ThemeMetadata.self, from: Data("""
      {
        "schemaVersion": 1,
        "id": "standard",
        "name": "Standard",
        "image": "background.jpg",
        "art": { "taskMode": "off" },
        "artworks": {
          "homeBackground": { "image": "background.jpg" },
          "homeHero": { "image": "hero.jpg" },
          "taskBackground": { "image": "task.jpg" }
        }
      }
      """.utf8))
    let standardItem = ThemeItem(
      libraryID: "custom-standard",
      metadata: standardMetadata,
      directoryURL: root,
      imageURL: root.appendingPathComponent("background.jpg"),
      previewFocus: ThemePreviewFocus(x: 0.5, y: 0.5),
      previewZoom: 1,
      modifiedAt: Date()
    )
    let converted = ThemeCompositionDraft.from(theme: standardItem, duplicate: true)
    precondition(converted.name == "Standard 副本")
    precondition(converted.composition.layers.count == 2)
    precondition(converted.composition.layers.allSatisfy { $0.asset?.hasPrefix("/") == true })
    precondition(converted.taskBackground.imageURL.lastPathComponent == "task.jpg")
    precondition(converted.composition.taskBackgroundHidden == true,
      "A standard theme converted with taskMode off must use the new source-background-only behavior.")

    let compositionMetadata = try decoder.decode(ThemeMetadata.self, from: Data("""
      {
        "schemaVersion": 2,
        "kind": "composition",
        "id": "composition",
        "name": "Composition",
        "image": "runtime-task.jpg",
        "artworks": {
          "taskBackground": {
            "image": "runtime-task.jpg",
            "focusX": 0.1,
            "focusY": 0.2,
            "zoom": 2,
            "effects": { "brightness": 0.6, "scrim": 0.7 }
          }
        },
        "composition": { "template": "blank", "layers": [] },
        "taskBackground": {
          "image": "source-task.jpg",
          "focusX": 0.72,
          "focusY": 0.34,
          "zoom": 1.25,
          "effects": { "brightness": 1.08, "saturation": 1.2 }
        }
      }
      """.utf8))
    let compositionItem = ThemeItem(
      libraryID: "custom-composition",
      metadata: compositionMetadata,
      directoryURL: root,
      imageURL: root.appendingPathComponent("runtime-task.jpg"),
      previewFocus: ThemePreviewFocus(x: 0.5, y: 0.5),
      previewZoom: 1,
      modifiedAt: Date()
    )
    let restoredComposition = ThemeCompositionDraft.from(theme: compositionItem, duplicate: false)
    precondition(restoredComposition.taskBackground.imageURL == root.appendingPathComponent("source-task.jpg"))
    precondition(restoredComposition.taskBackground.focusX == 0.72)
    precondition(restoredComposition.taskBackground.focusY == 0.34)
    precondition(restoredComposition.taskBackground.zoom == 1.25)
    precondition(restoredComposition.taskBackground.effects?.brightness == 1.08)
    precondition(restoredComposition.taskBackground.effects?.saturation == 1.2)
    precondition(restoredComposition.composition.taskBackgroundHidden == nil,
      "Early v2 themes must retain their original taskMode-off semantics until explicitly edited.")

    let earlyCompositionMetadata = try decoder.decode(ThemeMetadata.self, from: Data("""
      {
        "schemaVersion": 2,
        "kind": "composition",
        "id": "early-composition",
        "name": "Early Composition",
        "image": "runtime-task.jpg",
        "artworks": {
          "taskBackground": {
            "image": "runtime-task.jpg",
            "focusX": 0.1,
            "focusY": 0.2,
            "zoom": 2,
            "effects": { "brightness": 0.6, "scrim": 0.7 }
          }
        },
        "composition": { "template": "blank", "layers": [] }
      }
      """.utf8))
    let earlyCompositionItem = ThemeItem(
      libraryID: "custom-early-composition",
      metadata: earlyCompositionMetadata,
      directoryURL: root,
      imageURL: root.appendingPathComponent("runtime-task.jpg"),
      previewFocus: ThemePreviewFocus(x: 0.5, y: 0.5),
      previewZoom: 1,
      modifiedAt: Date()
    )
    let restoredEarlyComposition = ThemeCompositionDraft.from(
      theme: earlyCompositionItem,
      duplicate: false
    )
    precondition(restoredEarlyComposition.taskBackground.imageURL == root.appendingPathComponent("runtime-task.jpg"))
    precondition(restoredEarlyComposition.taskBackground.focusX == 0.5)
    precondition(restoredEarlyComposition.taskBackground.focusY == 0.5)
    precondition(restoredEarlyComposition.taskBackground.zoom == 1)
    precondition(restoredEarlyComposition.taskBackground.effects == .legacy)

    let oldV2Layer = try decoder.decode(ThemeLayer.self, from: Data("""
      {
        "id": "legacy-full-canvas",
        "type": "image",
        "region": "homeBackground",
        "wide": { "x": 0, "y": 0, "width": 1, "height": 1 },
        "compact": { "x": 0, "y": 0, "width": 1, "height": 1 },
        "asset": "background.jpg"
      }
      """.utf8))
    precondition(!oldV2Layer.isBackground)
    var oldV2Composition = ThemeComposition(template: .blank, layers: [oldV2Layer])
    oldV2Composition.promoteLegacyBackgrounds()
    precondition(oldV2Composition.backgroundLayer(for: .homeBackground)?.id == "legacy-full-canvas")

    var draft = ThemeCompositionDraft.newTheme(
      template: .blank,
      taskBackgroundURL: root.appendingPathComponent("task.jpg"),
      suggestedName: "  Designer  "
    )
    precondition(draft.composition.taskBackgroundHidden == false)
    _ = draft.composition.add(.image(
      assetURL: root.appendingPathComponent("hero.jpg"),
      region: .homeHero
    ))
    _ = draft.composition.add(.shape(
      .ellipse,
      region: .homeHeaderBadge,
      fill: "#ff3366",
      wide: ThemeLayerGeometry(x: 0.2, y: 0.2, width: 0.3, height: 0.5)
    ))
    draft.variantSettings.wide.homeHeaderBadge.motion = .float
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
    let rendered = ThemeCompositionRenderResult(
      outputDirectoryURL: root,
      wide: ThemeCompositionRenderedVariant(
        homeBackgroundURL: root.appendingPathComponent("wide-background.jpg"),
        homeHeroURL: root.appendingPathComponent("wide-hero.jpg"),
        suggestionCardsURL: root.appendingPathComponent("wide-cards.jpg"),
        composerURL: root.appendingPathComponent("wide-composer.jpg"),
        sidebarURL: root.appendingPathComponent("wide-sidebar.jpg"),
        homeHeaderBadgeURL: root.appendingPathComponent("wide-badge.png"),
        composerCornerDecalURL: nil
      ),
      compact: ThemeCompositionRenderedVariant(
        homeBackgroundURL: root.appendingPathComponent("compact-background.jpg"),
        homeHeroURL: root.appendingPathComponent("compact-hero.jpg"),
        suggestionCardsURL: nil,
        composerURL: nil,
        sidebarURL: nil,
        homeHeaderBadgeURL: root.appendingPathComponent("compact-badge.png"),
        composerCornerDecalURL: nil
      ),
      taskBackgroundURL: root.appendingPathComponent("task-output.jpg")
    )
    let request = ThemeCompositionOptionsRequest(
      origin: .create,
      draft: draft,
      rendered: rendered,
      apply: false
    )
    let requestJSON = try jsonObject(request)
    precondition(requestJSON["schemaVersion"] as? Int == 2)
    precondition(requestJSON["kind"] as? String == "composition")
    precondition(requestJSON["operation"] as? String == "create")
    precondition(requestJSON["libraryID"] == nil)
    precondition(requestJSON["apply"] as? Bool == false)
    precondition(requestJSON["name"] as? String == "Designer")
    precondition(requestJSON["safeArea"] == nil)
    precondition((requestJSON["art"] as? [String: Any])?["safeArea"] as? String == "none")
    let components = requestJSON["components"] as? [String: Any]
    precondition(Set(components?.keys.map { $0 } ?? []) == [
      "layout", "homeHero", "suggestionCards", "composer", "sidebar",
    ])
    let variants = requestJSON["variants"] as? [String: Any]
    let wide = variants?["wide"] as? [String: Any]
    let decorations = wide?["decorations"] as? [String: Any]
    let badge = decorations?["homeHeaderBadge"] as? [String: Any]
    precondition(badge?["motion"] as? String == "float")
    let wideArtworks = wide?["artworks"] as? [String: Any]
    precondition((wideArtworks?["suggestionCards"] as? [String: Any])?["image"] as? String
      == root.appendingPathComponent("wide-cards.jpg").path)
    precondition((wideArtworks?["composer"] as? [String: Any])?["image"] as? String
      == root.appendingPathComponent("wide-composer.jpg").path)
    precondition((wideArtworks?["sidebar"] as? [String: Any])?["image"] as? String
      == root.appendingPathComponent("wide-sidebar.jpg").path)
    let compact = variants?["compact"] as? [String: Any]
    let compactArtworks = compact?["artworks"] as? [String: Any]
    precondition(compactArtworks?["suggestionCards"] == nil)
    precondition(compactArtworks?["composer"] == nil)
    precondition(compactArtworks?["sidebar"] == nil)
    let persistedVariants = try decoder.decode(
      ThemeCompositionVariantsMetadata.self,
      from: JSONEncoder().encode(request.variants)
    )
    precondition(persistedVariants.wide.artworks.suggestionCards?.image
      == root.appendingPathComponent("wide-cards.jpg").path)
    precondition(persistedVariants.wide.artworks.composer?.image
      == root.appendingPathComponent("wide-composer.jpg").path)
    precondition(persistedVariants.wide.artworks.sidebar?.image
      == root.appendingPathComponent("wide-sidebar.jpg").path)
    precondition(persistedVariants.compact.artworks.suggestionCards == nil)
    let sourceTask = requestJSON["taskBackground"] as? [String: Any]
    precondition(sourceTask?["image"] as? String == root.appendingPathComponent("task.jpg").path)
    precondition(sourceTask?["focusX"] as? Double == 0.72)
    precondition(sourceTask?["focusY"] as? Double == 0.34)
    precondition(sourceTask?["zoom"] as? Double == 1.25)
    let compositionJSON = requestJSON["composition"] as? [String: Any]
    precondition(compositionJSON?["taskBackground"] == nil)
    precondition(compositionJSON?["taskBackgroundHidden"] as? Bool == false)
    let runtimeArtworks = requestJSON["artworks"] as? [String: Any]
    let runtimeTask = runtimeArtworks?["taskBackground"] as? [String: Any]
    precondition(runtimeTask?["image"] as? String == root.appendingPathComponent("task-output.jpg").path)
    precondition(runtimeTask?["focusX"] as? Double == 0.5)
    precondition(runtimeTask?["focusY"] as? Double == 0.5)
    precondition(runtimeTask?["zoom"] as? Double == 1)
    let runtimeTaskEffects = runtimeTask?["effects"] as? [String: Any]
    precondition(runtimeTaskEffects?["opacity"] as? Double == 1)
    precondition(runtimeTaskEffects?["brightness"] as? Double == 1)
    precondition(runtimeTaskEffects?["saturation"] as? Double == 1)
    precondition(runtimeTaskEffects?["blur"] as? Double == 0)
    precondition(runtimeTaskEffects?["scrim"] as? Double == 0)
    let layers = compositionJSON?["layers"] as? [[String: Any]]
    precondition(layers?.first(where: { $0["type"] as? String == "image" })?["asset"] as? String
      == root.appendingPathComponent("hero.jpg").path)

    var narrowLayout = ThemeComponentLayout.standard
    narrowLayout.contentWidth = 840
    var wideLayout = ThemeComponentLayout.standard
    wideLayout.contentWidth = 1320
    precondition(abs(narrowLayout.previewContentWidth(availableWidth: 1_000) - 636.363_636) < 0.001)
    precondition(wideLayout.previewContentWidth(availableWidth: 1_000) == 1_000)

    let encodedLegacy = try jsonObject(legacy)
    precondition(encodedLegacy["kind"] == nil)
    print("PASS: composition models preserve v1 themes and encode bounded v2 requests.")
  }

  private static func jsonObject<T: Encodable>(_ value: T) throws -> [String: Any] {
    try JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as! [String: Any]
  }

  private static func unwrap<T>(_ value: T?) throws -> T {
    guard let value else { throw TestError.missingValue }
    return value
  }

  private enum TestError: Error { case missingValue }
}
