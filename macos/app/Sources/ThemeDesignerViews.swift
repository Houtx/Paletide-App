import AppKit
import ImageIO
import SwiftUI

struct DesignerTemplatePickerSheet: View {
  @Environment(\.dismiss) private var dismiss
  let onSelect: (ThemeCompositionTemplate) -> Void

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        VStack(alignment: .leading, spacing: 3) {
          Text("选择设计师画布")
            .font(.system(size: 20, weight: .semibold))
          Text("模板只提供构图骨架，不包含人物或第三方素材。")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        Spacer()
        Button("取消") { dismiss() }
          .keyboardShortcut(.cancelAction)
      }
      .padding(20)

      Divider()

      LazyVGrid(
        columns: [GridItem(.flexible()), GridItem(.flexible())],
        spacing: 14
      ) {
        ForEach(ThemeCompositionTemplate.allCases) { template in
          Button {
            onSelect(template)
          } label: {
            VStack(alignment: .leading, spacing: 10) {
              DesignerTemplateThumbnail(template: template)
                .frame(height: 112)
              HStack(alignment: .firstTextBaseline) {
                Label(template.title, systemImage: template.symbol)
                  .font(.system(size: 14, weight: .semibold))
                Spacer()
                Image(systemName: "chevron.right")
                  .font(.caption.weight(.semibold))
                  .foregroundStyle(.tertiary)
              }
              Text(template.detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor))
            .overlay {
              RoundedRectangle(cornerRadius: 6)
                .stroke(Color(nsColor: .separatorColor))
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
          }
          .buttonStyle(.plain)
        }
      }
      .padding(18)
    }
    .frame(width: 720, height: 480)
  }
}

private struct DesignerTemplateThumbnail: View {
  let template: ThemeCompositionTemplate

  var body: some View {
    GeometryReader { geometry in
      ZStack {
        background
        switch template {
        case .blank:
          RoundedRectangle(cornerRadius: 4)
            .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            .foregroundStyle(.secondary.opacity(0.5))
            .padding(18)
          Image(systemName: "plus")
            .font(.system(size: 20, weight: .light))
            .foregroundStyle(.secondary)
        case .portraitPoster:
          Circle()
            .fill(Color.white.opacity(0.72))
            .frame(width: geometry.size.height * 0.84)
            .offset(x: geometry.size.width * 0.24, y: 8)
          VStack(alignment: .leading, spacing: 5) {
            Capsule().fill(Color(red: 0.52, green: 0.18, blue: 0.28)).frame(width: 68, height: 5)
            Capsule().fill(Color(red: 0.52, green: 0.18, blue: 0.28).opacity(0.42)).frame(width: 46, height: 3)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.leading, 24)
        case .neonStage:
          ForEach(0..<7, id: \.self) { index in
            Circle()
              .fill(index.isMultiple(of: 2) ? Color.cyan : Color.purple)
              .frame(width: CGFloat(3 + index % 3), height: CGFloat(3 + index % 3))
              .position(
                x: geometry.size.width * CGFloat(0.12 + Double((index * 31) % 77) / 100),
                y: geometry.size.height * CGFloat(0.14 + Double((index * 19) % 65) / 100)
              )
              .shadow(color: .cyan.opacity(0.7), radius: 4)
          }
          RoundedRectangle(cornerRadius: 7)
            .stroke(Color.cyan.opacity(0.8), lineWidth: 1.5)
            .padding(20)
            .shadow(color: .purple.opacity(0.65), radius: 8)
        case .paperJournal:
          RoundedRectangle(cornerRadius: 3)
            .fill(Color.white.opacity(0.72))
            .overlay { RoundedRectangle(cornerRadius: 3).stroke(Color.green.opacity(0.35)) }
            .padding(.horizontal, 30)
            .padding(.vertical, 14)
            .rotationEffect(.degrees(-1.8))
          HStack(spacing: 14) {
            Image(systemName: "leaf")
            Image(systemName: "paperplane")
          }
          .foregroundStyle(Color(red: 0.36, green: 0.40, blue: 0.23))
        }
      }
      .clipShape(RoundedRectangle(cornerRadius: 5))
    }
  }

  @ViewBuilder private var background: some View {
    switch template {
    case .blank:
      Color(nsColor: .underPageBackgroundColor)
    case .portraitPoster:
      Color(red: 0.96, green: 0.84, blue: 0.87)
    case .neonStage:
      LinearGradient(colors: [Color(red: 0.05, green: 0.06, blue: 0.24), .purple], startPoint: .topLeading, endPoint: .bottomTrailing)
    case .paperJournal:
      Color(red: 0.94, green: 0.93, blue: 0.87)
    }
  }
}

struct ThemeDesignerSheet: View {
  @EnvironmentObject private var model: AppModel
  @Environment(\.dismiss) private var dismiss

  let session: ThemeCompositionEditorSession
  private let baselineDraft: ThemeCompositionDraft

  @State private var draft: ThemeCompositionDraft
  @State private var page: DesignerPage = .home
  @State private var variant: ThemeLayoutVariant = .wide
  @State private var taskComponentVariant: ThemeLayoutVariant = .wide
  @State private var selectedLayerID: String?
  @State private var selectedBackgroundRegion: ThemeLayerRegion?
  @State private var canvasMode: DesignerCanvasMode = .edit
  @State private var inspectorMode: DesignerInspectorMode = .layer
  @State private var selectedComponent: DesignerComponentTarget = .homeHero
  @State private var undoStack: [ThemeCompositionDraft] = []
  @State private var redoStack: [ThemeCompositionDraft] = []
  @State private var continuousEditStart: ThemeCompositionDraft?

  init(session: ThemeCompositionEditorSession) {
    self.session = session
    var initialDraft = session.draft
    // `banner` belongs to the standard-theme runtime. A composition exports a
    // full task canvas, so keep old drafts on the supported ambient path.
    if initialDraft.taskMode == .banner { initialDraft.taskMode = .ambient }
    baselineDraft = initialDraft
    _draft = State(initialValue: initialDraft)
    let selectedLayerID = initialDraft.composition.layers.last(where: {
      !$0.isBackground && $0.region != .taskBackground
    })?.id
    _selectedLayerID = State(initialValue: selectedLayerID)
    _selectedBackgroundRegion = State(initialValue: selectedLayerID == nil ? .homeBackground : nil)
  }

  var body: some View {
    VStack(spacing: 0) {
      header
      Divider()
      GeometryReader { geometry in
        let usesCompactColumns = geometry.size.width < 1_180
        HStack(spacing: 0) {
          navigationColumn
            .frame(width: usesCompactColumns ? 220 : 250)
          Divider()
          canvasColumn
            .frame(maxWidth: .infinity, maxHeight: .infinity)
          Divider()
          inspectorColumn
            .frame(width: usesCompactColumns ? 280 : 310)
        }
      }
      Divider()
      footer
    }
    .frame(
      minWidth: 940,
      idealWidth: 1_160,
      minHeight: 620,
      idealHeight: 740
    )
    .background(EditorWindowConfigurator(
      minimumSize: NSSize(width: 940, height: 620),
      allowsClosing: !model.isBusy
    ))
    .interactiveDismissDisabled(model.isBusy)
    .alert(item: $model.notice) { makeUserNoticeAlert(for: $0, model: model) }
    .onChange(of: page) { nextPage in
      if nextPage == .task {
        selectedLayerID = taskEditableLayers.last?.id
        selectedBackgroundRegion = nil
        if inspectorMode == .components { inspectorMode = .layer }
      } else {
        if selectedLayerID.flatMap({ draft.composition.layer(id: $0) })?.region == .taskBackground {
          selectedLayerID = nil
        }
        if selectedLayerID == nil, selectedBackgroundRegion == nil {
          selectedBackgroundRegion = .homeBackground
        }
      }
    }
    .overlay {
      if model.isBusy {
        DesignerBusyOverlay(title: model.operationTitle) { model.cancelCurrentOperation() }
      }
    }
  }

  private var header: some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 2) {
        Text(session.origin.title)
          .font(.system(size: 18, weight: .semibold))
        Text("设计师模式 · \(draft.composition.template.title) · \(page.title)")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      Spacer()
      Picker("页面", selection: $page) {
        ForEach(DesignerPage.allCases) { page in
          Label(page.title, systemImage: page.symbol).tag(page)
        }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .frame(width: 190)

      Picker(page == .task ? "组件布局" : "布局", selection: layoutVariantBinding) {
        ForEach(ThemeLayoutVariant.allCases) { variant in
          Label(variant.title, systemImage: variant == .wide ? "rectangle" : "rectangle.portrait")
            .tag(variant)
        }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .frame(width: 190)

      Button(action: undo) { Image(systemName: "arrow.uturn.backward") }
        .disabled(undoStack.isEmpty || model.isBusy)
        .help("撤销")
      Button(action: redo) { Image(systemName: "arrow.uturn.forward") }
        .disabled(redoStack.isEmpty || model.isBusy)
        .help("重做")
      Button(action: restoreBaseline) { Image(systemName: "arrow.counterclockwise") }
        .disabled(draft == baselineDraft || model.isBusy)
        .help("恢复初始构图")
      ViewThatFits(in: .horizontal) {
        Label("仅保存在本机", systemImage: "lock.fill")
        Label("本机", systemImage: "lock.fill")
        Image(systemName: "lock.fill")
          .help("主题仅保存在本机")
      }
      .font(.caption)
      .foregroundStyle(.secondary)
    }
    .padding(.horizontal, 18)
    .frame(height: 64)
  }

  @ViewBuilder private var navigationColumn: some View {
    if page == .home {
      homeLayerColumn
    } else {
      taskNavigationColumn
    }
  }

  private var homeLayerColumn: some View {
    VStack(spacing: 0) {
      HStack {
        Text("首页画面")
          .font(.system(size: 14, weight: .semibold))
        Text("\(draft.composition.layers.count)/\(ThemeComposition.maximumLayerCount)")
          .font(.caption.monospacedDigit())
          .foregroundStyle(.secondary)
        Spacer()
        Menu {
          Button(action: addImageLayer) { Label("图片", systemImage: "photo") }
          Button { addTextLayer() } label: { Label("装饰文字", systemImage: "textformat") }
          Menu("基础形状") {
            Button { addShapeLayer(.rectangle) } label: { Label("矩形", systemImage: "rectangle") }
            Button { addShapeLayer(.ellipse) } label: { Label("椭圆", systemImage: "circle") }
            Button { addShapeLayer(.line) } label: { Label("线条", systemImage: "minus") }
          }
        } label: {
          Image(systemName: "plus")
        }
        .menuStyle(.borderlessButton)
        .help("添加图层")
        .disabled(draft.composition.layers.count >= ThemeComposition.maximumLayerCount)
      }
      .padding(.horizontal, 12)
      .frame(height: 44)

      Divider()

      VStack(alignment: .leading, spacing: 7) {
        Text("背景")
          .font(.caption.weight(.semibold))
          .foregroundStyle(.secondary)
        ForEach(ThemeLayerRegion.backgroundRegions) { region in
          DesignerBackgroundRow(
            region: region,
            fileName: backgroundLayer(for: region)?.asset.map {
              URL(fileURLWithPath: $0).lastPathComponent
            },
            isSelected: selectedBackgroundRegion == region,
            onSelect: { selectBackground(region) },
            onReplace: { replaceBackground(region) },
            onRemove: { removeBackground(region) }
          )
        }
      }
      .padding(10)

      Divider()

      HStack {
        Text("装饰图层")
          .font(.caption.weight(.semibold))
        Spacer()
        Text("\(editableLayers.count)")
          .font(.caption.monospacedDigit())
          .foregroundStyle(.secondary)
      }
      .padding(.horizontal, 12)
      .frame(height: 32)

      if editableLayers.isEmpty {
        VStack(spacing: 9) {
          Image(systemName: "square.3.layers.3d")
            .font(.system(size: 26))
            .foregroundStyle(.secondary)
          Text("添加图片、文字或形状")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        List(selection: $selectedLayerID) {
          ForEach(editableLayers) { layer in
            DesignerLayerRow(
              layer: layer,
              isSelected: selectedLayerID == layer.id,
              onToggleVisibility: { toggleLayerVisibility(layer.id) },
              onToggleLock: { toggleLayerLock(layer.id) }
            )
            .tag(Optional(layer.id))
          }
        }
        .listStyle(.sidebar)
        .onChange(of: selectedLayerID) { value in
          if value != nil { selectedBackgroundRegion = nil }
        }
      }

      Divider()

      HStack(spacing: 8) {
        Button(action: duplicateSelectedLayer) { Image(systemName: "plus.square.on.square") }
          .help("复制图层")
        Button(action: moveSelectedLayerUp) { Image(systemName: "arrow.up") }
          .help("上移一层")
        Button(action: moveSelectedLayerDown) { Image(systemName: "arrow.down") }
          .help("下移一层")
        Spacer()
        Button(role: .destructive, action: removeSelectedLayer) { Image(systemName: "trash") }
          .help("删除图层")
      }
      .buttonStyle(.borderless)
      .disabled(selectedLayer == nil)
      .padding(.horizontal, 12)
      .frame(height: 44)
    }
  }

  private var taskNavigationColumn: some View {
    VStack(spacing: 0) {
      HStack {
        VStack(alignment: .leading, spacing: 2) {
          Text("任务页")
            .font(.system(size: 14, weight: .semibold))
          Text("背景与任务装饰")
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        Spacer()
        Menu {
          Button(action: addImageLayer) { Label("图片", systemImage: "photo") }
          Button { addTextLayer() } label: { Label("装饰文字", systemImage: "textformat") }
          Menu("基础形状") {
            Button { addShapeLayer(.rectangle) } label: { Label("矩形", systemImage: "rectangle") }
            Button { addShapeLayer(.ellipse) } label: { Label("椭圆", systemImage: "circle") }
            Button { addShapeLayer(.line) } label: { Label("线条", systemImage: "minus") }
          }
        } label: {
          Image(systemName: "plus")
        }
        .menuStyle(.borderlessButton)
        .help("添加任务页图层")
        .disabled(draft.composition.layers.count >= ThemeComposition.maximumLayerCount)
      }
      .padding(.horizontal, 12)
      .frame(height: 52)

      Divider()

      VStack(alignment: .leading, spacing: 10) {
        DesignerTaskBackgroundCard(
          fileName: draft.taskBackground.imageURL.lastPathComponent,
          isHidden: draft.composition.taskBackgroundHidden == true,
          onReplace: replaceTaskBackground
        )
        HStack {
          Text("背景方式")
            .font(.caption)
            .foregroundStyle(.secondary)
          Spacer()
          Picker("背景方式", selection: compositionTaskModeBinding) {
            ForEach(compositionTaskModes) { mode in Text(mode.title).tag(mode) }
          }
          .pickerStyle(.menu)
          .labelsHidden()
          .frame(maxWidth: 118)
        }
        Button {
          inspectorMode = .theme
        } label: {
          Label("画面与配色", systemImage: "slider.horizontal.3")
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.borderless)
      }
      .padding(12)

      Divider()

      HStack {
        Text("任务装饰")
          .font(.caption.weight(.semibold))
        Spacer()
        Text("\(taskEditableLayers.count)")
          .font(.caption.monospacedDigit())
          .foregroundStyle(.secondary)
      }
      .padding(.horizontal, 12)
      .frame(height: 32)

      if taskEditableLayers.isEmpty {
        VStack(spacing: 9) {
          Image(systemName: "rectangle.3.group")
            .font(.system(size: 26))
            .foregroundStyle(.secondary)
          Text("添加图片、文字或形状")
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        List(selection: $selectedLayerID) {
          ForEach(taskEditableLayers) { layer in
            DesignerLayerRow(
              layer: layer,
              isSelected: selectedLayerID == layer.id,
              onToggleVisibility: { toggleLayerVisibility(layer.id) },
              onToggleLock: { toggleLayerLock(layer.id) }
            )
            .tag(Optional(layer.id))
          }
        }
        .listStyle(.sidebar)
        .onChange(of: selectedLayerID) { value in
          if value != nil { inspectorMode = .layer }
        }
      }

      Divider()

      HStack(spacing: 8) {
        Button(action: duplicateSelectedLayer) { Image(systemName: "plus.square.on.square") }
          .help("复制图层")
        Button(action: moveSelectedLayerUp) { Image(systemName: "arrow.up") }
          .help("上移一层")
        Button(action: moveSelectedLayerDown) { Image(systemName: "arrow.down") }
          .help("下移一层")
        Spacer()
        Button(role: .destructive, action: removeSelectedLayer) { Image(systemName: "trash") }
          .help("删除图层")
      }
      .buttonStyle(.borderless)
      .disabled(selectedLayer?.region != .taskBackground)
      .padding(.horizontal, 12)
      .frame(height: 44)
    }
  }

  private var canvasColumn: some View {
    VStack(spacing: 10) {
      HStack {
        Label(
          page == .task ? "1920 × 1200" : (variant == .wide ? "2560 × 1440" : "1600 × 1200"),
          systemImage: "viewfinder"
        )
          .font(.caption.monospacedDigit())
          .foregroundStyle(.secondary)
        Spacer()
        Picker("画布模式", selection: $canvasMode) {
          ForEach(DesignerCanvasMode.allCases) { mode in Text(mode.title).tag(mode) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(width: 150)
      }
      .padding(.horizontal, 4)

      Group {
        if page == .home {
          if canvasMode == .edit {
            ThemeDesignerCanvas(
              draft: draft,
              variant: variant,
              selectedLayerID: selectedLayerID,
              onSelect: {
                selectedLayerID = $0
                selectedBackgroundRegion = nil
                inspectorMode = .layer
              },
              onBeginContinuousEdit: beginContinuousEdit,
              onChangeGeometry: setGeometry,
              onEndContinuousEdit: endContinuousEdit
            )
            .background {
              DesignerScrollWheelCapture(
                isEnabled: selectedLayer?.type == .image && selectedLayer?.isBackground == false,
                onBegin: beginContinuousEdit,
                onScale: scaleSelectedLayer,
                onEnd: endContinuousEdit
              )
            }
          } else {
            ThemeDesignerRenderedCanvas(draft: draft, variant: variant)
          }
        } else {
          ThemeDesignerTaskCanvas(
            draft: draft,
            canvasMode: canvasMode,
            componentVariant: taskComponentVariant,
            selectedLayerID: selectedLayerID,
            onSelect: {
              selectedLayerID = $0
              inspectorMode = .layer
            },
            onBeginContinuousEdit: beginContinuousEdit,
            onChangeGeometry: setGeometry,
            onEndContinuousEdit: endContinuousEdit
          )
          .background {
            DesignerScrollWheelCapture(
              isEnabled: selectedLayer?.region == .taskBackground
                && selectedLayer?.type == .image
                && selectedLayer?.isBackground == false,
              onBegin: beginContinuousEdit,
              onScale: scaleSelectedLayer,
              onEnd: endContinuousEdit
            )
          }
        }
      }
      .aspectRatio(
        page == .task ? 16.0 / 10.0 : (variant == .wide ? 16.0 / 9.0 : 4.0 / 3.0),
        contentMode: .fit
      )
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color(nsColor: .underPageBackgroundColor))
      .overlay { Rectangle().stroke(Color(nsColor: .separatorColor)) }
      .clipped()

      HStack(spacing: 10) {
        Image(systemName: canvasMode == .rendered ? "checkmark.seal" : "hand.draw")
        Text(canvasHint)
        Spacer()
      }
      .font(.caption)
      .foregroundStyle(.secondary)
    }
    .padding(16)
  }

  private var inspectorColumn: some View {
    VStack(spacing: 0) {
      Picker("设置", selection: $inspectorMode) {
        ForEach(page == .home ? DesignerInspectorMode.allCases : [.layer, .theme]) { mode in
          Text(page == .task && mode == .layer ? "背景" : mode.title).tag(mode)
        }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      .padding(12)

      Divider()

      ScrollView {
        if page == .task, inspectorMode == .layer,
          selectedLayer?.region != .taskBackground {
          taskInspector
        } else {
          switch inspectorMode {
          case .layer:
            layerInspector
          case .components:
            componentsInspector
          case .theme:
            themeInspector
          }
        }
      }
    }
  }

  private var taskInspector: some View {
    VStack(alignment: .leading, spacing: 14) {
      DesignerInspectorHeader(title: "任务页背景", symbol: "bubble.left.and.bubble.right")
      DesignerInspectorGroup(title: "图片") {
        HStack {
          Text(draft.taskBackground.imageURL.lastPathComponent)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
          Spacer()
          Button("替换", action: replaceTaskBackground)
            .controlSize(.small)
        }
        Picker("显示方式", selection: compositionTaskModeBinding) {
          ForEach(compositionTaskModes) { mode in Text(mode.title).tag(mode) }
        }
      }
      DesignerInspectorGroup(title: "构图") {
        DesignerSlider(
          title: "焦点 X",
          value: taskArtworkBinding(\.focusX),
          range: 0...1,
          step: 0.01,
          percentage: true
        )
        DesignerSlider(
          title: "焦点 Y",
          value: taskArtworkBinding(\.focusY),
          range: 0...1,
          step: 0.01,
          percentage: true
        )
        DesignerSlider(title: "缩放", value: taskArtworkBinding(\.zoom), range: 1...3, step: 0.05)
        Button {
          updateDraft {
            $0.taskBackground.focusX = 0.5
            $0.taskBackground.focusY = 0.5
            $0.taskBackground.zoom = 1
          }
        } label: {
          Label("恢复居中", systemImage: "scope")
        }
        .controlSize(.small)
      }
      DesignerInspectorGroup(title: "画面") {
        DesignerSlider(
          title: "透明度",
          value: taskArtworkEffectsBinding(\.opacity),
          range: 0...1,
          step: 0.05,
          percentage: true
        )
        DesignerSlider(
          title: "亮度",
          value: taskArtworkEffectsBinding(\.brightness),
          range: 0.5...1.5,
          step: 0.05
        )
        DesignerSlider(
          title: "饱和度",
          value: taskArtworkEffectsBinding(\.saturation),
          range: 0...2,
          step: 0.05
        )
        DesignerSlider(title: "柔焦", value: taskArtworkEffectsBinding(\.blur), range: 0...16, step: 1)
        DesignerSlider(
          title: "遮罩",
          value: taskArtworkEffectsBinding(\.scrim),
          range: 0...0.85,
          step: 0.05,
          percentage: true
        )
      }
    }
    .padding(14)
  }

  @ViewBuilder private var layerInspector: some View {
    if let region = selectedBackgroundRegion {
      backgroundInspector(region)
    } else if let layer = selectedLayer {
      VStack(alignment: .leading, spacing: 14) {
        DesignerInspectorHeader(title: layer.displayName, symbol: symbol(for: layer.type))

        DesignerInspectorGroup(title: "布局") {
          Picker("区域", selection: layerBinding(\.region)) {
            ForEach(layerRegionsForCurrentPage) { region in Text(region.title).tag(region) }
          }
          DesignerGeometryControls(
            geometry: geometryBinding,
            onCenter: centerSelectedLayer
          )
        }

        DesignerInspectorGroup(title: "外观") {
          DesignerSlider(title: "透明度", value: layerBinding(\.opacity), range: 0...1, step: 0.05, percentage: true)
          Picker("混合", selection: layerBinding(\.blend)) {
            ForEach(ThemeLayerBlendMode.allCases) { mode in Text(mode.title).tag(mode) }
          }
          DesignerSlider(title: "阴影", value: layerBinding(\.shadow), range: 0...1, step: 0.05, percentage: true)
          Toggle("显示图层", isOn: layerBinding(\.visible))
          Toggle("锁定图层", isOn: layerBinding(\.locked))
        }

        switch layer.type {
        case .image:
          imageLayerInspector(layer)
        case .text:
          textLayerInspector
        case .shape:
          shapeLayerInspector
        }

        if layer.region == .homeHeaderBadge || layer.region == .composerCornerDecal {
          decorationInspector(region: layer.region)
        }
      }
      .padding(14)
    } else {
      VStack(spacing: 9) {
        Image(systemName: "cursorarrow.click.2")
          .font(.system(size: 26))
          .foregroundStyle(.secondary)
        Text("选择一个图层进行编辑")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, minHeight: 240)
      .padding()
    }
  }

  private func backgroundInspector(_ region: ThemeLayerRegion) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      DesignerInspectorHeader(title: region.title, symbol: region.symbol)
      DesignerInspectorGroup(title: "独立背景") {
        if let layer = backgroundLayer(for: region), let asset = layer.asset {
          HStack {
            Text(URL(fileURLWithPath: asset).lastPathComponent)
              .font(.caption)
              .foregroundStyle(.secondary)
              .lineLimit(1)
            Spacer()
            Button("替换") { replaceBackground(region) }
              .controlSize(.small)
            Button(role: .destructive) { removeBackground(region) } label: {
              Image(systemName: "trash")
            }
            .controlSize(.small)
            .help("移除背景图片")
          }
          Toggle("自定义裁切", isOn: backgroundCropEnabledBinding(region))
          if backgroundLayer(for: region)?.geometry(for: variant).crop != nil {
            DesignerSlider(
              title: "裁切 X",
              value: backgroundCropBinding(region, \.x),
              range: 0...0.99,
              step: 0.01,
              percentage: true
            )
            DesignerSlider(
              title: "裁切 Y",
              value: backgroundCropBinding(region, \.y),
              range: 0...0.99,
              step: 0.01,
              percentage: true
            )
            DesignerSlider(
              title: "裁切宽",
              value: backgroundCropBinding(region, \.width),
              range: 0.01...1,
              step: 0.01,
              percentage: true
            )
            DesignerSlider(
              title: "裁切高",
              value: backgroundCropBinding(region, \.height),
              range: 0.01...1,
              step: 0.01,
              percentage: true
            )
          }
        } else {
          Button { replaceBackground(region) } label: {
            Label("选择背景图片", systemImage: "photo.badge.plus")
              .frame(maxWidth: .infinity)
          }
        }
      }
      if region != .homeBackground {
        DesignerInspectorGroup(title: "容器材质") {
          Picker("材质", selection: componentStyleBinding(region.componentTarget, \.surface.material)) {
            ForEach(ThemeSurfaceMaterial.allCases) { material in Text(material.title).tag(material) }
          }
          DesignerSlider(
            title: "透明度",
            value: componentStyleBinding(region.componentTarget, \.surface.opacity),
            range: 0.35...1,
            step: 0.05,
            percentage: true
          )
          DesignerSlider(
            title: "圆角",
            value: componentStyleBinding(region.componentTarget, \.surface.cornerRadius),
            range: 8...20,
            step: 1
          )
        }
      }
    }
    .padding(14)
  }

  private func imageLayerInspector(_ layer: ThemeLayer) -> some View {
    DesignerInspectorGroup(title: "图片") {
      HStack {
        Text(layer.asset.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "未选择")
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(1)
        Spacer()
        Button("替换", action: replaceSelectedImage)
          .controlSize(.small)
      }
      Toggle("自定义裁切", isOn: cropEnabledBinding)
      if selectedLayer?.geometry(for: variant).crop != nil {
        DesignerSlider(title: "裁切 X", value: cropBinding(\.x), range: 0...0.99, step: 0.01, percentage: true)
        DesignerSlider(title: "裁切 Y", value: cropBinding(\.y), range: 0...0.99, step: 0.01, percentage: true)
        DesignerSlider(title: "裁切宽", value: cropBinding(\.width), range: 0.01...1, step: 0.01, percentage: true)
        DesignerSlider(title: "裁切高", value: cropBinding(\.height), range: 0.01...1, step: 0.01, percentage: true)
      }
    }
  }

  private var textLayerInspector: some View {
    DesignerInspectorGroup(title: "装饰文字") {
      TextField("文字", text: optionalStringBinding(\.text, fallback: "Text"))
        .textFieldStyle(.roundedBorder)
      Picker("字体", selection: optionalBinding(\.font, fallback: .sans)) {
        ForEach(ThemeLayerFont.allCases) { font in Text(font.title).tag(font) }
      }
      DesignerHexColorControl(title: "颜色", value: optionalStringBinding(\.color, fallback: "#20252B"))
      DesignerSlider(title: "字号", value: optionalDoubleBinding(\.fontSize, fallback: 0.08), range: 0.01...0.5, step: 0.01, percentage: true)
      Picker("对齐", selection: optionalBinding(\.alignment, fallback: .left)) {
        ForEach(ThemeLayerTextAlignment.allCases) { alignment in Text(alignment.title).tag(alignment) }
      }
      .pickerStyle(.segmented)
    }
  }

  private var shapeLayerInspector: some View {
    DesignerInspectorGroup(title: "形状") {
      Picker("形状", selection: optionalBinding(\.shape, fallback: .rectangle)) {
        ForEach(ThemeLayerShape.allCases) { shape in Text(shape.title).tag(shape) }
      }
      if selectedLayer?.shape != .line {
        DesignerHexColorControl(title: "填充", value: optionalStringBinding(\.fill, fallback: "#FFFFFF"))
      }
      DesignerHexColorControl(title: "描边", value: optionalStringBinding(\.stroke, fallback: "#20252B"))
      DesignerSlider(title: "线宽", value: optionalDoubleBinding(\.strokeWidth, fallback: 0.01), range: 0...0.1, step: 0.005, percentage: true)
    }
  }

  private func decorationInspector(region: ThemeLayerRegion) -> some View {
    DesignerInspectorGroup(title: "实时装饰") {
      DesignerSlider(
        title: "显示强度",
        value: decorationBinding(region: region, \.opacity),
        range: 0...1,
        step: 0.05,
        percentage: true
      )
      Picker("动效", selection: decorationBinding(region: region, \.motion)) {
        ForEach(ThemeDecorationMotion.allCases) { motion in Text(motion.title).tag(motion) }
      }
      Text("动效只使用位移与透明度，Reduce Motion 时自动停止。")
        .font(.caption2)
        .foregroundStyle(.secondary)
    }
  }

  private var componentsInspector: some View {
    VStack(alignment: .leading, spacing: 14) {
      DesignerInspectorHeader(title: "原生组件", symbol: "macwindow")

      DesignerInspectorGroup(title: "页面布局") {
        DesignerSlider(title: "主视觉高度", value: draftBinding(\.components.layout.heroHeight), range: 260...520, step: 10)
        DesignerSlider(title: "内容宽度", value: draftBinding(\.components.layout.contentWidth), range: 840...1320, step: 20)
        DesignerSlider(title: "外边距", value: draftBinding(\.components.layout.outerMargin), range: 16...48, step: 2)
        DesignerSlider(title: "卡片间距", value: draftBinding(\.components.layout.cardGap), range: 8...24, step: 1)
        DesignerSlider(title: "卡片重叠", value: draftBinding(\.components.layout.cardOverlap), range: 0...96, step: 4)
      }

      DesignerInspectorGroup(title: "区域材质") {
        Picker("区域", selection: $selectedComponent) {
          ForEach(DesignerComponentTarget.allCases) { component in Text(component.title).tag(component) }
        }
        Picker("材质", selection: componentStyleBinding(\.surface.material)) {
          ForEach(ThemeSurfaceMaterial.allCases) { material in Text(material.title).tag(material) }
        }
        DesignerSlider(title: "透明度", value: componentStyleBinding(\.surface.opacity), range: 0.35...1, step: 0.05, percentage: true)
        DesignerSlider(title: "模糊", value: componentStyleBinding(\.surface.blur), range: 0...30, step: 1)
        DesignerSlider(title: "边框", value: componentStyleBinding(\.surface.border), range: 0...1, step: 0.05, percentage: true)
        DesignerSlider(title: "圆角", value: componentStyleBinding(\.surface.cornerRadius), range: 8...20, step: 1)
        DesignerSlider(title: "阴影", value: componentStyleBinding(\.surface.shadow), range: 0...1, step: 0.05, percentage: true)
        Picker("光效", selection: componentStyleBinding(\.glow.mode)) {
          ForEach(ThemeGlowMode.allCases) { mode in Text(mode.title).tag(mode) }
        }
        if selectedComponentStyle.glow.mode != .off {
          DesignerSlider(title: "光效强度", value: componentStyleBinding(\.glow.intensity), range: 0...1, step: 0.05, percentage: true)
        }
      }
    }
    .padding(14)
  }

  private var themeInspector: some View {
    VStack(alignment: .leading, spacing: 14) {
      DesignerInspectorHeader(title: "主题与文案", symbol: "paintpalette")
      DesignerInspectorGroup(title: "基本") {
        TextField("主题名称", text: draftBinding(\.name))
          .textFieldStyle(.roundedBorder)
        Picker("外观", selection: draftBinding(\.appearance)) {
          ForEach(ThemeAppearance.allCases) { appearance in Text(appearance.title).tag(appearance) }
        }
        .pickerStyle(.segmented)
      }
      DesignerInspectorGroup(title: "首页文案") {
        TextField("副标题", text: draftBinding(\.tagline))
          .textFieldStyle(.roundedBorder)
        TextField("项目标签", text: draftBinding(\.projectLabel))
          .textFieldStyle(.roundedBorder)
        Text("只调整 Paletide 管理的装饰文案，不改写 Codex 按钮或导航内容。")
          .font(.caption2)
          .foregroundStyle(.secondary)
      }
      DesignerInspectorGroup(title: "配色") {
        Picker("方式", selection: paletteModeBinding) {
          ForEach(ThemePaletteMode.allCases) { mode in Text(mode.title).tag(mode) }
        }
        .pickerStyle(.segmented)
        if draft.palette.mode == .custom {
          DesignerHexColorControl(title: "主色", value: paletteColorBinding(\.accent))
          DesignerHexColorControl(title: "背景", value: paletteColorBinding(\.background))
          DesignerHexColorControl(title: "面板", value: paletteColorBinding(\.panel))
          DesignerHexColorControl(title: "文字", value: paletteColorBinding(\.text))
        }
      }
      DesignerInspectorGroup(title: "任务页") {
        HStack {
          Text(draft.taskBackground.imageURL.lastPathComponent)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
          Spacer()
          Button("替换", action: replaceTaskBackground)
            .controlSize(.small)
        }
        Picker("方式", selection: compositionTaskModeBinding) {
          ForEach(compositionTaskModes) { mode in Text(mode.title).tag(mode) }
        }
      }
    }
    .padding(14)
  }

  private var footer: some View {
    HStack {
      Button("取消") {
        model.cancelCompositionEditor()
        dismiss()
      }
      .keyboardShortcut(.cancelAction)
      .disabled(model.isBusy)
      ViewThatFits(in: .horizontal) {
        Label("请仅使用你有权使用的图片、肖像、字体和商标", systemImage: "checkmark.shield")
        Label("请确认素材授权", systemImage: "checkmark.shield")
        Image(systemName: "checkmark.shield")
          .help("请仅使用你有权使用的图片、肖像、字体和商标")
      }
      .font(.caption)
      .foregroundStyle(.secondary)
      Spacer()
      Button("仅保存") { save(apply: false) }
        .disabled(!canSave || model.isBusy)
      Button {
        save(apply: true)
      } label: {
        Label("保存并应用", systemImage: "checkmark")
      }
      .buttonStyle(.borderedProminent)
      .keyboardShortcut(.defaultAction)
      .disabled(!canSave || model.isBusy)
    }
    .padding(.horizontal, 16)
    .frame(height: 58)
  }
}

struct ThemeDesignerWindowHost: View {
  @EnvironmentObject private var model: AppModel
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    Group {
      if let session = model.pendingCompositionEditor {
        ThemeDesignerSheet(session: session)
          .id(session.id)
      } else {
        Color.clear
          .frame(minWidth: 940, minHeight: 620)
          .task { dismiss() }
      }
    }
    .onChange(of: model.pendingCompositionEditor?.id) { sessionID in
      if sessionID == nil { dismiss() }
    }
    .onDisappear {
      guard model.pendingCompositionEditor != nil, !model.isBusy else { return }
      model.cancelCompositionEditor()
    }
  }
}

private extension ThemeDesignerSheet {
  var layoutVariantBinding: Binding<ThemeLayoutVariant> {
    page == .task ? $taskComponentVariant : $variant
  }

  var compositionTaskModes: [ThemeTaskMode] {
    ThemeTaskMode.allCases.filter { $0 != .banner }
  }

  var compositionTaskModeBinding: Binding<ThemeTaskMode> {
    Binding(
      get: { draft.taskMode == .banner ? .ambient : draft.taskMode },
      set: { value in
        updateDraft {
          let mode = value == .banner ? .ambient : value
          $0.taskMode = mode
          $0.composition.taskBackgroundHidden = mode == .off
        }
      }
    )
  }

  var selectedLayer: ThemeLayer? {
    guard let selectedLayerID else { return nil }
    return draft.composition.layer(id: selectedLayerID)
  }

  var editableLayers: [ThemeLayer] {
    page == .task ? taskEditableLayers : homeEditableLayers
  }

  var homeEditableLayers: [ThemeLayer] {
    draft.composition.layers.filter { !$0.isBackground && $0.region != .taskBackground }
  }

  var taskEditableLayers: [ThemeLayer] {
    draft.composition.layers.filter { !$0.isBackground && $0.region == .taskBackground }
  }

  var activeLayoutVariant: ThemeLayoutVariant {
    page == .task ? .wide : variant
  }

  var newLayerRegion: ThemeLayerRegion {
    if page == .task { return .taskBackground }
    if let selectedLayer, selectedLayer.region != .taskBackground { return selectedLayer.region }
    return selectedBackgroundRegion ?? .homeHero
  }

  var layerRegionsForCurrentPage: [ThemeLayerRegion] {
    page == .task ? [.taskBackground] : ThemeLayerRegion.allCases.filter { $0 != .taskBackground }
  }

  var canvasHint: String {
    if page == .task, canvasMode == .rendered {
      return "最终效果使用与保存相同的任务页构图器。"
    }
    if page == .task { return "拖动任务装饰，滚轮缩放图片；最终效果会一并烘焙。" }
    if canvasMode == .rendered { return "最终效果使用与保存相同的 Core Graphics 构图器。" }
    return selectedLayer?.type == .image
      ? "拖动移动，滚轮缩放；控制点可调整尺寸与旋转。"
      : "拖动图层，控制点可调整尺寸与旋转。"
  }

  func backgroundLayer(for region: ThemeLayerRegion) -> ThemeLayer? {
    draft.composition.backgroundLayer(for: region)
  }

  func selectBackground(_ region: ThemeLayerRegion) {
    selectedBackgroundRegion = region
    selectedLayerID = nil
    inspectorMode = .layer
  }

  func replaceBackground(_ region: ThemeLayerRegion) {
    let target = region == .homeBackground ? region.title : "\(region.title)背景"
    guard let url = model.selectThemeImage(
      title: "选择\(target)",
      purpose: "设计师模式「\(target)」"
    ) else { return }
    var didSet = false
    updateDraft { next in
      didSet = next.composition.setBackground(url, for: region)
    }
    if didSet {
      selectBackground(region)
    } else {
      model.notice = UserNotice(
        kind: .error,
        title: "无法添加背景",
        message: "图层或图片素材数量已达到上限，请移除不需要的素材后再试。"
      )
    }
  }

  func removeBackground(_ region: ThemeLayerRegion) {
    updateDraft { $0.composition.removeBackground(for: region) }
    selectBackground(region)
  }

  var selectedComponentStyle: ThemeComponentStyle {
    componentStyle(in: draft.components, target: selectedComponent)
  }

  var canSave: Bool {
    let nameOK = !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let taskOK = FileManager.default.isReadableFile(atPath: draft.taskBackground.imageURL.path)
    let assetsOK = draft.composition.layers.allSatisfy { layer in
      guard layer.type == .image else { return true }
      guard let asset = layer.asset, asset.hasPrefix("/") else { return false }
      return FileManager.default.isReadableFile(atPath: asset)
    }
    return nameOK && taskOK && assetsOK && draft.composition.isWithinLimits
  }

  func symbol(for type: ThemeLayerType) -> String {
    switch type {
    case .image: return "photo"
    case .text: return "textformat"
    case .shape: return "square.on.circle"
    }
  }

  func updateDraft(_ mutation: (inout ThemeCompositionDraft) -> Void) {
    var next = draft
    mutation(&next)
    guard next != draft else { return }
    undoStack.append(draft)
    if undoStack.count > 50 { undoStack.removeFirst(undoStack.count - 50) }
    redoStack.removeAll()
    draft = next
  }

  func beginContinuousEdit() {
    if continuousEditStart == nil { continuousEditStart = draft }
  }

  func setGeometry(layerID: String, geometry: ThemeLayerGeometry) {
    guard let index = draft.composition.layers.firstIndex(where: { $0.id == layerID }) else { return }
    if activeLayoutVariant == .wide {
      draft.composition.layers[index].wide = geometry
    } else {
      draft.composition.layers[index].compact = geometry
    }
  }

  func scaleSelectedLayer(_ factor: Double) {
    guard factor.isFinite, factor > 0,
      let selectedLayerID,
      let index = draft.composition.layers.firstIndex(where: { $0.id == selectedLayerID }),
      !draft.composition.layers[index].locked,
      !draft.composition.layers[index].isBackground
    else { return }
    var geometry = draft.composition.layers[index].geometry(for: activeLayoutVariant)
    let oldWidth = geometry.width
    let oldHeight = geometry.height
    geometry.width = min(2, max(0.001, oldWidth * factor))
    geometry.height = min(2, max(0.001, oldHeight * factor))
    geometry.x = min(1.5, max(-0.5, geometry.x + (oldWidth - geometry.width) / 2))
    geometry.y = min(1.5, max(-0.5, geometry.y + (oldHeight - geometry.height) / 2))
    draft.composition.layers[index].setGeometry(geometry, for: activeLayoutVariant)
  }

  func endContinuousEdit() {
    guard let start = continuousEditStart else { return }
    continuousEditStart = nil
    guard start != draft else { return }
    undoStack.append(start)
    if undoStack.count > 50 { undoStack.removeFirst(undoStack.count - 50) }
    redoStack.removeAll()
  }

  func undo() {
    guard let previous = undoStack.popLast() else { return }
    redoStack.append(draft)
    draft = previous
    repairSelection()
  }

  func redo() {
    guard let next = redoStack.popLast() else { return }
    undoStack.append(draft)
    draft = next
    repairSelection()
  }

  func restoreBaseline() {
    guard draft != baselineDraft else { return }
    undoStack.append(draft)
    redoStack.removeAll()
    draft = baselineDraft
    repairSelection()
  }

  func repairSelection() {
    if let selectedLayerID,
      let layer = draft.composition.layer(id: selectedLayerID),
      (page == .task ? layer.region == .taskBackground : layer.region != .taskBackground) {
      return
    }
    selectedLayerID = editableLayers.last?.id
    if selectedLayerID == nil, page == .home { selectedBackgroundRegion = .homeBackground }
  }

  func addImageLayer() {
    let region = newLayerRegion
    guard let url = model.selectThemeImage(
      title: "选择透明图片或装饰素材",
      purpose: "设计师模式「\(region.title)」新图片图层"
    ) else { return }
    let layer = ThemeLayer.image(
      assetURL: url,
      region: region,
      wide: ThemeLayerGeometry(x: 0.58, y: 0.10, width: 0.34, height: 0.78),
      compact: ThemeLayerGeometry(x: 0.50, y: 0.12, width: 0.44, height: 0.72)
    )
    var added = false
    updateDraft { next in
      added = next.composition.add(layer)
    }
    if added {
      selectedLayerID = layer.id
      selectedBackgroundRegion = nil
      inspectorMode = .layer
    } else {
      presentLayerLimitNotice()
    }
  }

  func addTextLayer() {
    let region = newLayerRegion
    let layer = ThemeLayer.text(
      "装饰文字",
      region: region,
      color: draft.palette.colors.text,
      font: .serif,
      fontSize: 0.08,
      wide: ThemeLayerGeometry(x: 0.08, y: 0.22, width: 0.46, height: 0.18),
      compact: ThemeLayerGeometry(x: 0.08, y: 0.18, width: 0.70, height: 0.18)
    )
    var added = false
    updateDraft { next in
      added = next.composition.add(layer)
    }
    if added {
      selectedLayerID = layer.id
      selectedBackgroundRegion = nil
      inspectorMode = .layer
    } else {
      presentLayerLimitNotice()
    }
  }

  func addShapeLayer(_ shape: ThemeLayerShape) {
    let region = newLayerRegion
    let layer = ThemeLayer.shape(
      shape,
      region: region,
      fill: shape == .line ? nil : draft.palette.colors.panel,
      stroke: draft.palette.colors.accent,
      strokeWidth: 0.008,
      wide: ThemeLayerGeometry(x: 0.16, y: 0.18, width: 0.48, height: shape == .line ? 0.05 : 0.42),
      compact: ThemeLayerGeometry(x: 0.12, y: 0.18, width: 0.70, height: shape == .line ? 0.05 : 0.38)
    )
    var added = false
    updateDraft { next in
      added = next.composition.add(layer)
    }
    if added {
      selectedLayerID = layer.id
      selectedBackgroundRegion = nil
      inspectorMode = .layer
    } else {
      presentLayerLimitNotice()
    }
  }

  func duplicateSelectedLayer() {
    guard let selectedLayerID else { return }
    var copyID: String?
    updateDraft { copyID = $0.composition.duplicate(id: selectedLayerID) }
    if let copyID {
      self.selectedLayerID = copyID
    } else {
      presentLayerLimitNotice()
    }
  }

  func removeSelectedLayer() {
    guard let selectedLayerID else { return }
    let pageIndex = editableLayers.firstIndex { $0.id == selectedLayerID } ?? 0
    updateDraft { $0.composition.remove(id: selectedLayerID) }
    let remainingLayers = editableLayers
    let nextIndex = min(pageIndex, max(0, remainingLayers.count - 1))
    self.selectedLayerID = remainingLayers.isEmpty ? nil : remainingLayers[nextIndex].id
    if self.selectedLayerID == nil, page == .home { selectedBackgroundRegion = .homeBackground }
  }

  func presentLayerLimitNotice() {
    model.notice = UserNotice(
      kind: .error,
      title: "无法添加图层",
      message: "每个设计师主题最多可使用 \(ThemeComposition.maximumLayerCount) 个图层和 \(ThemeComposition.maximumImageAssetCount) 张不同图片。请先移除不需要的图层或复用已有图片。"
    )
  }

  func moveLayers(from offsets: IndexSet, to destination: Int) {
    updateDraft { $0.composition.layers.move(fromOffsets: offsets, toOffset: destination) }
  }

  func moveSelectedLayerUp() {
    guard let selectedLayerID,
      let pageIndex = editableLayers.firstIndex(where: { $0.id == selectedLayerID }),
      pageIndex < editableLayers.count - 1,
      let destination = draft.composition.layers.firstIndex(where: {
        $0.id == editableLayers[pageIndex + 1].id
      })
    else { return }
    updateDraft { $0.composition.move(id: selectedLayerID, to: destination) }
  }

  func moveSelectedLayerDown() {
    guard let selectedLayerID,
      let pageIndex = editableLayers.firstIndex(where: { $0.id == selectedLayerID }),
      pageIndex > 0,
      let destination = draft.composition.layers.firstIndex(where: {
        $0.id == editableLayers[pageIndex - 1].id
      })
    else { return }
    updateDraft { $0.composition.move(id: selectedLayerID, to: destination) }
  }

  func toggleLayerVisibility(_ id: String) {
    updateDraft { next in
      guard let index = next.composition.layers.firstIndex(where: { $0.id == id }) else { return }
      next.composition.layers[index].visible.toggle()
    }
  }

  func toggleLayerLock(_ id: String) {
    updateDraft { next in
      guard let index = next.composition.layers.firstIndex(where: { $0.id == id }) else { return }
      next.composition.layers[index].locked.toggle()
    }
  }

  func centerSelectedLayer() {
    guard let selectedLayerID,
      let index = draft.composition.layers.firstIndex(where: { $0.id == selectedLayerID })
    else { return }
    updateDraft { next in
      var geometry = next.composition.layers[index].geometry(for: activeLayoutVariant)
      geometry.x = (1 - geometry.width) / 2
      geometry.y = (1 - geometry.height) / 2
      next.composition.layers[index].setGeometry(geometry, for: activeLayoutVariant)
    }
  }

  func replaceSelectedImage() {
    guard let selectedLayerID,
      let layer = draft.composition.layer(id: selectedLayerID),
      let url = model.selectThemeImage(
        title: "替换图层图片",
        purpose: "设计师模式「\(layer.displayName)」图层"
      )
    else { return }
    updateDraft { next in
      guard let index = next.composition.layers.firstIndex(where: { $0.id == selectedLayerID }) else { return }
      next.composition.layers[index].asset = url.standardizedFileURL.path
    }
  }

  func replaceTaskBackground() {
    guard let url = model.selectThemeImage(
      title: "选择任务页背景",
      purpose: "设计师模式「任务页背景」"
    ) else { return }
    updateDraft {
      let previous = $0.taskBackground
      $0.taskBackground = ThemeArtworkDraft(
        role: .taskBackground,
        imageURL: url,
        automaticFocus: true,
        effects: previous.effects
      )
      $0.composition.taskBackgroundHidden = false
      if $0.taskMode == .off { $0.taskMode = .ambient }
    }
  }

  func save(apply: Bool) {
    var savedDraft = draft.normalized
    if savedDraft.taskMode == .banner { savedDraft.taskMode = .ambient }
    Task {
      await model.saveCompositionEditor(
        draft: savedDraft,
        origin: session.origin,
        apply: apply
      )
    }
  }

  func draftBinding<Value>(_ keyPath: WritableKeyPath<ThemeCompositionDraft, Value>) -> Binding<Value> {
    Binding(
      get: { draft[keyPath: keyPath] },
      set: { value in updateDraft { $0[keyPath: keyPath] = value } }
    )
  }

  func layerBinding<Value>(_ keyPath: WritableKeyPath<ThemeLayer, Value>) -> Binding<Value> {
    Binding(
      get: { selectedLayer![keyPath: keyPath] },
      set: { value in
        guard let selectedLayerID else { return }
        updateDraft { next in
          guard let index = next.composition.layers.firstIndex(where: { $0.id == selectedLayerID }) else { return }
          next.composition.layers[index][keyPath: keyPath] = value
        }
      }
    )
  }

  var geometryBinding: Binding<ThemeLayerGeometry> {
    Binding(
      get: { selectedLayer?.geometry(for: activeLayoutVariant) ?? ThemeLayerGeometry() },
      set: { value in
        guard let selectedLayerID else { return }
        updateDraft { next in
          guard let index = next.composition.layers.firstIndex(where: { $0.id == selectedLayerID }) else { return }
          next.composition.layers[index].setGeometry(value, for: activeLayoutVariant)
        }
      }
    )
  }

  var cropEnabledBinding: Binding<Bool> {
    Binding(
      get: { selectedLayer?.geometry(for: activeLayoutVariant).crop != nil },
      set: { enabled in
        var geometry = selectedLayer?.geometry(for: activeLayoutVariant) ?? ThemeLayerGeometry()
        geometry.crop = enabled ? ThemeLayerCrop() : nil
        geometryBinding.wrappedValue = geometry
      }
    )
  }

  func cropBinding(_ keyPath: WritableKeyPath<ThemeLayerCrop, Double>) -> Binding<Double> {
    Binding(
      get: { selectedLayer?.geometry(for: activeLayoutVariant).crop?[keyPath: keyPath] ?? 0 },
      set: { value in
        var geometry = selectedLayer?.geometry(for: activeLayoutVariant) ?? ThemeLayerGeometry()
        var crop = geometry.crop ?? ThemeLayerCrop()
        crop[keyPath: keyPath] = value
        geometry.crop = crop.normalized
        geometryBinding.wrappedValue = geometry
      }
    )
  }

  func backgroundCropEnabledBinding(_ region: ThemeLayerRegion) -> Binding<Bool> {
    Binding(
      get: { backgroundLayer(for: region)?.geometry(for: variant).crop != nil },
      set: { enabled in
        updateBackgroundGeometry(region) { geometry in
          geometry.crop = enabled ? ThemeLayerCrop() : nil
        }
      }
    )
  }

  func backgroundCropBinding(
    _ region: ThemeLayerRegion,
    _ keyPath: WritableKeyPath<ThemeLayerCrop, Double>
  ) -> Binding<Double> {
    Binding(
      get: { backgroundLayer(for: region)?.geometry(for: variant).crop?[keyPath: keyPath] ?? 0 },
      set: { value in
        updateBackgroundGeometry(region) { geometry in
          var crop = geometry.crop ?? ThemeLayerCrop()
          crop[keyPath: keyPath] = value
          geometry.crop = crop.normalized
        }
      }
    )
  }

  func updateBackgroundGeometry(
    _ region: ThemeLayerRegion,
    mutation: (inout ThemeLayerGeometry) -> Void
  ) {
    guard let layerID = backgroundLayer(for: region)?.id else { return }
    updateDraft { next in
      guard let index = next.composition.layers.firstIndex(where: { $0.id == layerID }) else { return }
      var geometry = next.composition.layers[index].geometry(for: variant)
      mutation(&geometry)
      next.composition.layers[index].setGeometry(geometry.normalized, for: variant)
    }
  }

  func taskArtworkBinding<Value>(
    _ keyPath: WritableKeyPath<ThemeArtworkDraft, Value>
  ) -> Binding<Value> {
    Binding(
      get: { draft.taskBackground[keyPath: keyPath] },
      set: { value in updateDraft { $0.taskBackground[keyPath: keyPath] = value } }
    )
  }

  func taskArtworkEffectsBinding(
    _ keyPath: WritableKeyPath<ThemeArtworkEffects, Double>
  ) -> Binding<Double> {
    Binding(
      get: {
        let effects = draft.taskBackground.effects ?? draft.effects?.artwork ?? .legacy
        return effects[keyPath: keyPath]
      },
      set: { value in
        updateDraft { next in
          var effects = next.taskBackground.effects ?? next.effects?.artwork ?? .legacy
          effects[keyPath: keyPath] = value
          next.taskBackground.effects = effects.normalized
        }
      }
    )
  }

  func optionalStringBinding(
    _ keyPath: WritableKeyPath<ThemeLayer, String?>,
    fallback: String
  ) -> Binding<String> {
    Binding(
      get: { selectedLayer?[keyPath: keyPath] ?? fallback },
      set: { layerBinding(keyPath).wrappedValue = $0 }
    )
  }

  func optionalDoubleBinding(
    _ keyPath: WritableKeyPath<ThemeLayer, Double?>,
    fallback: Double
  ) -> Binding<Double> {
    Binding(
      get: { selectedLayer?[keyPath: keyPath] ?? fallback },
      set: { layerBinding(keyPath).wrappedValue = $0 }
    )
  }

  func optionalBinding<Value>(
    _ keyPath: WritableKeyPath<ThemeLayer, Value?>,
    fallback: Value
  ) -> Binding<Value> {
    Binding(
      get: { selectedLayer?[keyPath: keyPath] ?? fallback },
      set: { layerBinding(keyPath).wrappedValue = $0 }
    )
  }

  var paletteModeBinding: Binding<ThemePaletteMode> {
    Binding(
      get: { draft.palette.mode },
      set: { mode in
        updateDraft {
          $0.palette.mode = mode
          $0.palette.persistenceMode = mode == .automatic ? .auto : .custom
        }
      }
    )
  }

  func paletteColorBinding(_ keyPath: WritableKeyPath<ThemeColors, String>) -> Binding<String> {
    Binding(
      get: { draft.palette.colors[keyPath: keyPath] },
      set: { value in
        updateDraft {
          $0.palette.mode = .custom
          $0.palette.persistenceMode = .custom
          $0.palette.colors[keyPath: keyPath] = ThemeColorCodec.hex(value) ?? value
        }
      }
    )
  }

  func componentStyle(in styles: ThemeComponentStyles, target: DesignerComponentTarget) -> ThemeComponentStyle {
    switch target {
    case .homeHero: return styles.homeHero
    case .suggestionCards: return styles.suggestionCards
    case .composer: return styles.composer
    case .sidebar: return styles.sidebar
    }
  }

  func setComponentStyle(
    _ style: ThemeComponentStyle,
    target: DesignerComponentTarget,
    in styles: inout ThemeComponentStyles
  ) {
    switch target {
    case .homeHero: styles.homeHero = style
    case .suggestionCards: styles.suggestionCards = style
    case .composer: styles.composer = style
    case .sidebar: styles.sidebar = style
    }
  }

  func componentStyleBinding<Value>(
    _ keyPath: WritableKeyPath<ThemeComponentStyle, Value>
  ) -> Binding<Value> {
    componentStyleBinding(selectedComponent, keyPath)
  }

  func componentStyleBinding<Value>(
    _ target: DesignerComponentTarget,
    _ keyPath: WritableKeyPath<ThemeComponentStyle, Value>
  ) -> Binding<Value> {
    Binding(
      get: { componentStyle(in: draft.components, target: target)[keyPath: keyPath] },
      set: { value in
        updateDraft { next in
          var style = componentStyle(in: next.components, target: target)
          style[keyPath: keyPath] = value
          setComponentStyle(style, target: target, in: &next.components)
        }
      }
    )
  }

  func decorationBinding<Value>(
    region: ThemeLayerRegion,
    _ keyPath: WritableKeyPath<ThemeDecorationPresentation, Value>
  ) -> Binding<Value> {
    Binding(
      get: { decorationPresentation(region: region)[keyPath: keyPath] },
      set: { value in
        updateDraft { next in
          var settings = variant == .wide ? next.variantSettings.wide : next.variantSettings.compact
          if region == .homeHeaderBadge {
            settings.homeHeaderBadge[keyPath: keyPath] = value
          } else {
            settings.composerCornerDecal[keyPath: keyPath] = value
          }
          if variant == .wide { next.variantSettings.wide = settings }
          else { next.variantSettings.compact = settings }
        }
      }
    )
  }

  func decorationPresentation(region: ThemeLayerRegion) -> ThemeDecorationPresentation {
    let settings = variant == .wide ? draft.variantSettings.wide : draft.variantSettings.compact
    return region == .homeHeaderBadge ? settings.homeHeaderBadge : settings.composerCornerDecal
  }
}

private extension ThemeLayer {
  func geometry(for variant: ThemeLayoutVariant) -> ThemeLayerGeometry {
    variant == .wide ? wide : compact
  }

  mutating func setGeometry(_ geometry: ThemeLayerGeometry, for variant: ThemeLayoutVariant) {
    if variant == .wide { wide = geometry }
    else { compact = geometry }
  }
}

private enum DesignerInspectorMode: String, CaseIterable, Identifiable {
  case layer
  case components
  case theme

  var id: String { rawValue }
  var title: String {
    switch self {
    case .layer: return "图层"
    case .components: return "组件"
    case .theme: return "主题"
    }
  }
}

private enum DesignerPage: String, CaseIterable, Identifiable {
  case home
  case task

  var id: String { rawValue }
  var title: String { self == .home ? "首页" : "任务页" }
  var symbol: String { self == .home ? "house" : "bubble.left.and.bubble.right" }
}

private enum DesignerCanvasMode: String, CaseIterable, Identifiable {
  case edit
  case rendered

  var id: String { rawValue }
  var title: String { self == .edit ? "编辑" : "最终效果" }
}

private enum DesignerComponentTarget: String, CaseIterable, Identifiable {
  case homeHero
  case suggestionCards
  case composer
  case sidebar

  var id: String { rawValue }
  var title: String {
    switch self {
    case .homeHero: return "主视觉"
    case .suggestionCards: return "建议卡"
    case .composer: return "输入区"
    case .sidebar: return "侧边栏"
    }
  }
}

private extension ThemeLayerRegion {
  static let backgroundRegions: [ThemeLayerRegion] = [
    .homeBackground, .homeHero, .suggestionCards, .composer, .sidebar,
  ]

  var symbol: String {
    switch self {
    case .homeBackground: return "rectangle.fill"
    case .homeHero: return "sparkles.rectangle.stack"
    case .suggestionCards: return "rectangle.grid.2x2"
    case .composer: return "text.bubble"
    case .sidebar: return "sidebar.left"
    case .homeHeaderBadge: return "rectangle.topthird.inset.filled"
    case .composerCornerDecal: return "seal"
    case .taskBackground: return "bubble.left.and.bubble.right"
    }
  }

  var componentTarget: DesignerComponentTarget {
    switch self {
    case .homeBackground, .homeHero, .homeHeaderBadge:
      return .homeHero
    case .suggestionCards:
      return .suggestionCards
    case .composer, .composerCornerDecal:
      return .composer
    case .sidebar:
      return .sidebar
    case .taskBackground:
      return .composer
    }
  }
}

private extension ThemeLayerBlendMode {
  var title: String {
    switch self {
    case .normal: return "正常"
    case .multiply: return "正片叠底"
    case .screen: return "滤色"
    case .overlay: return "叠加"
    }
  }

  var swiftUIBlendMode: BlendMode {
    switch self {
    case .normal: return .normal
    case .multiply: return .multiply
    case .screen: return .screen
    case .overlay: return .overlay
    }
  }
}

private extension ThemeLayerShape {
  var title: String {
    switch self {
    case .rectangle: return "矩形"
    case .ellipse: return "椭圆"
    case .line: return "线条"
    }
  }
}

private extension ThemeLayerTextAlignment {
  var title: String {
    switch self {
    case .left: return "左"
    case .center: return "中"
    case .right: return "右"
    }
  }

  var swiftUIAlignment: TextAlignment {
    switch self {
    case .left: return .leading
    case .center: return .center
    case .right: return .trailing
    }
  }

  var frameAlignment: Alignment {
    switch self {
    case .left: return .leading
    case .center: return .center
    case .right: return .trailing
    }
  }
}

private extension ThemeDecorationMotion {
  var title: String {
    switch self {
    case .off: return "关闭"
    case .float: return "漂浮"
    case .pulse: return "呼吸"
    }
  }
}

private struct DesignerLayerRow: View {
  let layer: ThemeLayer
  let isSelected: Bool
  let onToggleVisibility: () -> Void
  let onToggleLock: () -> Void

  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: symbol)
        .foregroundStyle(layer.visible ? Color.accentColor : .secondary)
        .frame(width: 18)
      VStack(alignment: .leading, spacing: 2) {
        Text(layer.displayName)
          .font(.caption.weight(isSelected ? .semibold : .regular))
          .lineLimit(1)
        Text(layer.region.title)
          .font(.caption2)
          .foregroundStyle(.secondary)
      }
      Spacer(minLength: 4)
      Button(action: onToggleVisibility) {
        Image(systemName: layer.visible ? "eye" : "eye.slash")
      }
      .buttonStyle(.borderless)
      .help(layer.visible ? "隐藏图层" : "显示图层")
      Button(action: onToggleLock) {
        Image(systemName: layer.locked ? "lock.fill" : "lock.open")
      }
      .buttonStyle(.borderless)
      .help(layer.locked ? "解锁图层" : "锁定图层")
    }
    .padding(.vertical, 3)
    .opacity(layer.visible ? 1 : 0.58)
  }

  private var symbol: String {
    switch layer.type {
    case .image: return "photo"
    case .text: return "textformat"
    case .shape: return "square.on.circle"
    }
  }
}

private struct DesignerBackgroundRow: View {
  let region: ThemeLayerRegion
  let fileName: String?
  let isSelected: Bool
  let onSelect: () -> Void
  let onReplace: () -> Void
  let onRemove: () -> Void

  var body: some View {
    HStack(spacing: 7) {
      Image(systemName: region.symbol)
        .foregroundStyle(isSelected ? Color.accentColor : .secondary)
        .frame(width: 17)
      VStack(alignment: .leading, spacing: 1) {
        Text(region.title)
          .font(.caption.weight(isSelected ? .semibold : .regular))
        Text(fileName ?? "使用主题颜色")
          .font(.caption2)
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
      Spacer(minLength: 2)
      Button(action: onReplace) {
        Image(systemName: fileName == nil ? "photo.badge.plus" : "arrow.triangle.2.circlepath")
      }
      .buttonStyle(.borderless)
      .help(fileName == nil ? "选择背景图片" : "替换背景图片")
      if fileName != nil {
        Button(role: .destructive, action: onRemove) {
          Image(systemName: "xmark.circle")
        }
        .buttonStyle(.borderless)
        .help("移除背景图片")
      }
    }
    .padding(.horizontal, 7)
    .frame(height: 34)
    .background(isSelected ? Color.accentColor.opacity(0.12) : Color.clear)
    .clipShape(RoundedRectangle(cornerRadius: 5))
    .contentShape(Rectangle())
    .onTapGesture(perform: onSelect)
  }
}

private struct DesignerTaskBackgroundCard: View {
  let fileName: String
  let isHidden: Bool
  let onReplace: () -> Void

  var body: some View {
    HStack(spacing: 9) {
      Image(systemName: "photo.on.rectangle.angled")
        .font(.system(size: 17))
        .foregroundStyle(Color.accentColor)
      VStack(alignment: .leading, spacing: 2) {
        Text("页面背景")
          .font(.caption.weight(.semibold))
        Text(isHidden ? "背景图片已隐藏" : fileName)
          .font(.caption2)
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
      Spacer()
      Button("替换", action: onReplace)
        .controlSize(.small)
    }
    .padding(10)
    .background(Color(nsColor: .controlBackgroundColor))
    .overlay { RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)) }
    .clipShape(RoundedRectangle(cornerRadius: 6))
  }
}

private struct DesignerInspectorHeader: View {
  let title: String
  let symbol: String

  var body: some View {
    Label(title, systemImage: symbol)
      .font(.system(size: 15, weight: .semibold))
      .lineLimit(1)
  }
}

private struct DesignerInspectorGroup<Content: View>: View {
  let title: String
  @ViewBuilder let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      Text(title)
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
      content
    }
    .padding(11)
    .background(Color(nsColor: .controlBackgroundColor))
    .overlay { RoundedRectangle(cornerRadius: 5).stroke(Color(nsColor: .separatorColor)) }
    .clipShape(RoundedRectangle(cornerRadius: 5))
  }
}

private struct DesignerSlider: View {
  let title: String
  @Binding var value: Double
  let range: ClosedRange<Double>
  let step: Double
  var percentage = false

  init(
    title: String,
    value: Binding<Double>,
    range: ClosedRange<Double>,
    step: Double,
    percentage: Bool = false
  ) {
    self.title = title
    _value = value
    self.range = range
    self.step = step
    self.percentage = percentage
  }

  var body: some View {
    HStack(spacing: 8) {
      Text(title)
        .frame(width: 72, alignment: .leading)
      Slider(value: $value, in: range, step: step)
      Text(displayValue)
        .monospacedDigit()
        .frame(width: 52, alignment: .trailing)
    }
    .font(.caption)
  }

  private var displayValue: String {
    if percentage { return "\(Int((value * 100).rounded()))%" }
    return value.rounded() == value ? "\(Int(value))" : String(format: "%.2f", value)
  }
}

private struct DesignerGeometryControls: View {
  @Binding var geometry: ThemeLayerGeometry
  let onCenter: () -> Void

  var body: some View {
    VStack(spacing: 8) {
      HStack {
        Text("位置").font(.caption)
        Spacer()
        Button(action: onCenter) { Label("居中", systemImage: "scope") }
          .controlSize(.small)
      }
      HStack(spacing: 8) {
        DesignerNumberField(title: "X", value: binding(\.x), range: -0.5...1.5)
        DesignerNumberField(title: "Y", value: binding(\.y), range: -0.5...1.5)
      }
      HStack(spacing: 8) {
        DesignerNumberField(title: "W", value: binding(\.width), range: 0.001...2)
        DesignerNumberField(title: "H", value: binding(\.height), range: 0.001...2)
      }
      DesignerSlider(title: "旋转", value: binding(\.rotation), range: -180...180, step: 1)
      Toggle("在当前布局隐藏", isOn: binding(\.hidden))
    }
  }

  private func binding<Value>(_ keyPath: WritableKeyPath<ThemeLayerGeometry, Value>) -> Binding<Value> {
    Binding(
      get: { geometry[keyPath: keyPath] },
      set: { geometry[keyPath: keyPath] = $0 }
    )
  }
}

private struct DesignerNumberField: View {
  let title: String
  @Binding var value: Double
  let range: ClosedRange<Double>

  var body: some View {
    HStack(spacing: 5) {
      Text(title)
        .font(.caption.monospaced())
        .foregroundStyle(.secondary)
      TextField(title, value: $value, format: .number.precision(.fractionLength(2)))
        .textFieldStyle(.roundedBorder)
        .frame(minWidth: 65)
        .onSubmit { value = min(range.upperBound, max(range.lowerBound, value)) }
    }
  }
}

private struct DesignerHexColorControl: View {
  let title: String
  @Binding var value: String

  var body: some View {
    HStack {
      Text(title).font(.caption)
      Spacer()
      Text(value)
        .font(.caption.monospaced())
        .foregroundStyle(.secondary)
      ColorPicker(title, selection: colorBinding, supportsOpacity: false)
        .labelsHidden()
        .frame(width: 28)
    }
  }

  private var colorBinding: Binding<Color> {
    Binding(
      get: { Color(designerHex: value) },
      set: { value = $0.designerHexString }
    )
  }
}

private struct DesignerBusyOverlay: View {
  let title: String
  let onCancel: () -> Void

  var body: some View {
    ZStack {
      Color.black.opacity(0.16).ignoresSafeArea()
      HStack(spacing: 12) {
        ProgressView().controlSize(.small)
        Text(title).font(.system(size: 13, weight: .medium))
        Divider().frame(height: 18)
        Button("取消", action: onCancel).buttonStyle(.borderless)
      }
      .padding(.horizontal, 14)
      .frame(height: 48)
      .background(.regularMaterial)
      .clipShape(RoundedRectangle(cornerRadius: 6))
      .shadow(color: .black.opacity(0.16), radius: 18, y: 7)
    }
  }
}

private struct DesignerScrollWheelCapture: NSViewRepresentable {
  let isEnabled: Bool
  let onBegin: () -> Void
  let onScale: (Double) -> Void
  let onEnd: () -> Void

  func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

  func makeNSView(context: Context) -> NSView {
    let view = PassThroughView(frame: .zero)
    context.coordinator.attach(to: view)
    return view
  }

  func updateNSView(_ nsView: NSView, context: Context) {
    context.coordinator.parent = self
    context.coordinator.view = nsView
  }

  static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
    coordinator.detach()
  }

  final class Coordinator {
    var parent: DesignerScrollWheelCapture
    weak var view: NSView?
    private var monitor: Any?
    private var isScaling = false
    private var finishWorkItem: DispatchWorkItem?

    init(parent: DesignerScrollWheelCapture) {
      self.parent = parent
    }

    func attach(to view: NSView) {
      self.view = view
      monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
        self?.handle(event) ?? event
      }
    }

    func detach() {
      finishWorkItem?.cancel()
      if isScaling { parent.onEnd() }
      isScaling = false
      if let monitor { NSEvent.removeMonitor(monitor) }
      monitor = nil
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
      guard parent.isEnabled,
        let view,
        event.window === view.window,
        view.bounds.contains(view.convert(event.locationInWindow, from: nil))
      else { return event }
      let delta = Double(event.scrollingDeltaY)
      guard delta.isFinite, abs(delta) > 0.001 else { return event }
      if !isScaling {
        isScaling = true
        parent.onBegin()
      }
      let sensitivity = event.hasPreciseScrollingDeltas ? 0.012 : 0.08
      parent.onScale(min(1.35, max(0.74, exp(delta * sensitivity))))
      finishWorkItem?.cancel()
      let workItem = DispatchWorkItem { [weak self] in
        guard let self, self.isScaling else { return }
        self.isScaling = false
        self.parent.onEnd()
      }
      finishWorkItem = workItem
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: workItem)
      return nil
    }
  }

  private final class PassThroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
  }
}

private struct ThemeDesignerCanvas: View {
  let draft: ThemeCompositionDraft
  let variant: ThemeLayoutVariant
  let selectedLayerID: String?
  let onSelect: (String) -> Void
  let onBeginContinuousEdit: () -> Void
  let onChangeGeometry: (String, ThemeLayerGeometry) -> Void
  let onEndContinuousEdit: () -> Void

  var body: some View {
    GeometryReader { proxy in
      let layout = DesignerCanvasLayout(size: proxy.size, draft: draft, variant: variant)
      ZStack(alignment: .topLeading) {
        Color(designerHex: draft.palette.colors.background)

        liveArtwork(in: .homeBackground)
          .frame(width: layout.main.width, height: layout.main.height)
          .position(x: layout.main.midX, y: layout.main.midY)

        DesignerNativeSidebar(
          colors: draft.palette.colors,
          style: draft.components.sidebar,
          liveArtwork: AnyView(liveArtwork(in: .sidebar))
        )
        .frame(width: layout.sidebar.width, height: layout.sidebar.height)
        .position(x: layout.sidebar.midX, y: layout.sidebar.midY)

        DesignerNativeHeader(colors: draft.palette.colors)
          .frame(width: layout.main.width, height: layout.header.height)
          .position(x: layout.header.midX, y: layout.header.midY)

        DesignerNativeSurface(
          colors: draft.palette.colors,
          style: draft.components.homeHero,
          cornerRadius: draft.components.homeHero.surface.cornerRadius
        ) {
          liveArtwork(in: .homeHero)
        }
        .frame(width: layout.hero.width, height: layout.hero.height)
        .position(x: layout.hero.midX, y: layout.hero.midY)

        DesignerSuggestionCards(
          colors: draft.palette.colors,
          style: draft.components.suggestionCards,
          gap: layout.cardGap,
          liveArtwork: AnyView(liveArtwork(in: .suggestionCards))
        )
        .frame(width: layout.cards.width, height: layout.cards.height)
        .position(x: layout.cards.midX, y: layout.cards.midY)

        DesignerComposerMock(
          colors: draft.palette.colors,
          style: draft.components.composer,
          liveArtwork: AnyView(liveArtwork(in: .composer))
        )
        .frame(width: layout.composer.width, height: layout.composer.height)
        .position(x: layout.composer.midX, y: layout.composer.midY)

        liveArtwork(in: .homeHeaderBadge)
          .opacity(decoration(.homeHeaderBadge).opacity)
          .frame(width: layout.headerBadge.width, height: layout.headerBadge.height)
          .position(x: layout.headerBadge.midX, y: layout.headerBadge.midY)
        liveArtwork(in: .composerCornerDecal)
          .opacity(decoration(.composerCornerDecal).opacity)
          .frame(width: layout.composerDecal.width, height: layout.composerDecal.height)
          .position(x: layout.composerDecal.midX, y: layout.composerDecal.midY)
      }
      .coordinateSpace(name: "designer-canvas")
      .clipped()
    }
  }

  private func liveArtwork(in region: ThemeLayerRegion) -> some View {
    ThemeDesignerLiveArtwork(
      draft: draft,
      variant: variant,
      region: region,
      selectedLayerID: selectedLayerID,
      onSelect: onSelect,
      onBeginContinuousEdit: onBeginContinuousEdit,
      onChangeGeometry: onChangeGeometry,
      onEndContinuousEdit: onEndContinuousEdit
    )
  }

  private func decoration(_ region: ThemeLayerRegion) -> ThemeDecorationPresentation {
    let settings = variant == .wide ? draft.variantSettings.wide : draft.variantSettings.compact
    return region == .homeHeaderBadge ? settings.homeHeaderBadge : settings.composerCornerDecal
  }
}

private struct ThemeDesignerLiveArtwork: View {
  let draft: ThemeCompositionDraft
  let variant: ThemeLayoutVariant
  let region: ThemeLayerRegion
  let selectedLayerID: String?
  let onSelect: (String) -> Void
  let onBeginContinuousEdit: () -> Void
  let onChangeGeometry: (String, ThemeLayerGeometry) -> Void
  let onEndContinuousEdit: () -> Void

  var body: some View {
    GeometryReader { proxy in
      let destination = CGRect(origin: .zero, size: proxy.size)
      let projection = ThemeCompositionRenderer.previewProjection(
        for: variant,
        region: region,
        in: destination
      )
      let visibleLayers = draft.composition.layers.filter { $0.region == region && $0.visible }
      let orderedLayers = visibleLayers.filter(\.isBackground)
        + visibleLayers.filter { !$0.isBackground }
      ZStack(alignment: .topLeading) {
        ForEach(orderedLayers) { layer in
          let geometry = layer.geometry(for: variant)
          if !geometry.hidden {
            DesignerPlacedLayer(
              layer: layer,
              geometry: geometry,
              projection: projection,
              isSelected: selectedLayerID == layer.id,
              onSelect: { onSelect(layer.id) },
              onBeginContinuousEdit: onBeginContinuousEdit,
              onChangeGeometry: { onChangeGeometry(layer.id, $0) },
              onEndContinuousEdit: onEndContinuousEdit
            )
          }
        }
      }
      .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
      .clipped()
    }
  }
}

private struct ThemeDesignerTaskCanvas: View {
  let draft: ThemeCompositionDraft
  let canvasMode: DesignerCanvasMode
  let componentVariant: ThemeLayoutVariant
  let selectedLayerID: String?
  let onSelect: (String) -> Void
  let onBeginContinuousEdit: () -> Void
  let onChangeGeometry: (String, ThemeLayerGeometry) -> Void
  let onEndContinuousEdit: () -> Void

  @State private var backgroundImage: CGImage?
  @State private var componentImages: [ThemeLayerRegion: CGImage] = [:]
  @State private var renderError: String?
  @State private var isRendering = false

  var body: some View {
    GeometryReader { proxy in
      let sidebarWidth = proxy.size.width * 0.18
      let mainRect = CGRect(
        x: sidebarWidth,
        y: 0,
        width: proxy.size.width - sidebarWidth,
        height: proxy.size.height
      )
      ZStack(alignment: .topLeading) {
        Color(designerHex: draft.palette.colors.background)

        taskBackground
          .frame(width: mainRect.width, height: mainRect.height)
          .position(x: mainRect.midX, y: mainRect.midY)

        if canvasMode == .edit {
          ThemeDesignerLiveArtwork(
            draft: draft,
            variant: .wide,
            region: .taskBackground,
            selectedLayerID: selectedLayerID,
            onSelect: onSelect,
            onBeginContinuousEdit: onBeginContinuousEdit,
            onChangeGeometry: onChangeGeometry,
            onEndContinuousEdit: onEndContinuousEdit
          )
          .frame(width: mainRect.width, height: mainRect.height)
          .position(x: mainRect.midX, y: mainRect.midY)
        }

        DesignerNativeSidebar(
          colors: draft.palette.colors,
          style: draft.components.sidebar,
          artwork: canvasMode == .rendered ? componentImages[.sidebar] : nil,
          liveArtwork: liveComponentArtwork(in: .sidebar)
        )
          .frame(width: sidebarWidth, height: proxy.size.height)
          .position(x: sidebarWidth / 2, y: proxy.size.height / 2)

        DesignerNativeHeader(colors: draft.palette.colors)
          .frame(width: mainRect.width, height: max(24, proxy.size.height * 0.075))
          .position(x: mainRect.midX, y: max(24, proxy.size.height * 0.075) / 2)

        DesignerTaskConversationMock(colors: draft.palette.colors)
          .frame(width: mainRect.width * 0.68, height: proxy.size.height * 0.63)
          .position(x: mainRect.midX, y: proxy.size.height * 0.46)

        DesignerComposerMock(
          colors: draft.palette.colors,
          style: draft.components.composer,
          artwork: canvasMode == .rendered ? componentImages[.composer] : nil,
          liveArtwork: liveComponentArtwork(in: .composer)
        )
          .frame(width: mainRect.width * 0.72, height: proxy.size.height * 0.15)
          .position(x: mainRect.midX, y: proxy.size.height * 0.88)

        if isRendering, renderError == nil {
          ProgressView()
            .controlSize(.small)
            .position(x: mainRect.midX, y: mainRect.midY)
        }
        if let renderError {
          Text(renderError)
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(10)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .frame(width: mainRect.width * 0.6)
            .position(x: mainRect.midX, y: mainRect.midY)
        }
      }
      .coordinateSpace(name: "designer-canvas")
      .clipped()
    }
    .task(id: TaskCanvasPreviewKey(
      draft: draft,
      canvasMode: canvasMode,
      componentVariant: componentVariant
    )) {
      await renderPreview()
    }
  }

  @ViewBuilder private var taskBackground: some View {
    if draft.taskMode == .off && draft.composition.taskBackgroundHidden != true {
      Color(designerHex: draft.palette.colors.background)
    } else if let backgroundImage {
      Image(decorative: backgroundImage, scale: 1)
        .resizable()
        .aspectRatio(contentMode: .fill)
        .clipped()
    } else {
      Color.clear
    }
  }

  private func liveComponentArtwork(in region: ThemeLayerRegion) -> AnyView? {
    guard canvasMode == .edit else { return nil }
    return AnyView(ThemeDesignerLiveArtwork(
      draft: draft,
      variant: componentVariant,
      region: region,
      selectedLayerID: selectedLayerID,
      onSelect: onSelect,
      onBeginContinuousEdit: onBeginContinuousEdit,
      onChangeGeometry: onChangeGeometry,
      onEndContinuousEdit: onEndContinuousEdit
    ))
  }

  @MainActor
  private func renderPreview() async {
    backgroundImage = nil
    componentImages = [:]
    renderError = nil
    isRendering = true
    defer { isRendering = false }
    do {
      try await Task.sleep(for: .milliseconds(160))
      try Task.checkCancellation()
      let source = draft
      let mode = canvasMode
      let previewVariant = componentVariant
      let task = Task.detached(priority: .userInitiated) {
        let renderer = ThemeCompositionRenderer()
        let background: CGImage?
        if source.taskMode == .off && source.composition.taskBackgroundHidden != true {
          background = nil
        } else {
          background = try renderer.previewTaskImage(
            for: source,
            includeLayers: mode == .rendered,
            maximumPixelSize: 1200,
            cancellationCheck: { try Task.checkCancellation() }
          )
        }

        var components: [ThemeLayerRegion: CGImage] = [:]
        if mode == .rendered {
          for region in [ThemeLayerRegion.sidebar, .composer] {
            guard ThemeCompositionRenderer.hasRenderableLayers(
              in: source.composition,
              variant: previewVariant,
              region: region
            ) else { continue }
            components[region] = try renderer.previewImage(
              for: source,
              variant: previewVariant,
              region: region,
              maximumPixelSize: 1200,
              cancellationCheck: { try Task.checkCancellation() }
            )
          }
        }
        return TaskCanvasRenderedPreview(
          background: background,
          componentImages: components
        )
      }
      let rendered = try await withTaskCancellationHandler {
        try await task.value
      } onCancel: {
        task.cancel()
      }
      try Task.checkCancellation()
      backgroundImage = rendered.background
      componentImages = rendered.componentImages
    } catch is CancellationError {
      return
    } catch {
      guard !Task.isCancelled else { return }
      renderError = error.localizedDescription
    }
  }
}

private struct TaskCanvasRenderedPreview {
  let background: CGImage?
  let componentImages: [ThemeLayerRegion: CGImage]
}

private struct TaskCanvasPreviewKey: Hashable {
  let draft: ThemeCompositionDraft
  let canvasMode: DesignerCanvasMode
  let componentVariant: ThemeLayoutVariant
}

private struct ThemeDesignerRenderedCanvas: View {
  let draft: ThemeCompositionDraft
  let variant: ThemeLayoutVariant

  @State private var images: [ThemeLayerRegion: CGImage] = [:]
  @State private var renderError: String?

  var body: some View {
    GeometryReader { proxy in
      let layout = DesignerCanvasLayout(size: proxy.size, draft: draft, variant: variant)
      ZStack(alignment: .topLeading) {
        Color(designerHex: draft.palette.colors.background)

        renderedImage(.homeBackground)
          .frame(width: layout.main.width, height: layout.main.height)
          .position(x: layout.main.midX, y: layout.main.midY)

        DesignerNativeSidebar(
          colors: draft.palette.colors,
          style: draft.components.sidebar,
          artwork: images[.sidebar]
        )
          .frame(width: layout.sidebar.width, height: layout.sidebar.height)
          .position(x: layout.sidebar.midX, y: layout.sidebar.midY)

        DesignerNativeHeader(colors: draft.palette.colors)
          .frame(width: layout.main.width, height: layout.header.height)
          .position(x: layout.header.midX, y: layout.header.midY)

        DesignerNativeSurface(
          colors: draft.palette.colors,
          style: draft.components.homeHero,
          cornerRadius: draft.components.homeHero.surface.cornerRadius
        ) {
          renderedImage(.homeHero)
        }
        .frame(width: layout.hero.width, height: layout.hero.height)
        .position(x: layout.hero.midX, y: layout.hero.midY)

        DesignerSuggestionCards(
          colors: draft.palette.colors,
          style: draft.components.suggestionCards,
          gap: layout.cardGap,
          artwork: images[.suggestionCards]
        )
        .frame(width: layout.cards.width, height: layout.cards.height)
        .position(x: layout.cards.midX, y: layout.cards.midY)

        DesignerComposerMock(
          colors: draft.palette.colors,
          style: draft.components.composer,
          artwork: images[.composer]
        )
          .frame(width: layout.composer.width, height: layout.composer.height)
          .position(x: layout.composer.midX, y: layout.composer.midY)

        if images[.homeHeaderBadge] != nil {
          renderedImage(.homeHeaderBadge)
            .opacity(decoration(.homeHeaderBadge).opacity)
            .frame(width: layout.headerBadge.width, height: layout.headerBadge.height)
            .position(x: layout.headerBadge.midX, y: layout.headerBadge.midY)
        }
        if images[.composerCornerDecal] != nil {
          renderedImage(.composerCornerDecal)
            .opacity(decoration(.composerCornerDecal).opacity)
            .frame(width: layout.composerDecal.width, height: layout.composerDecal.height)
            .position(x: layout.composerDecal.midX, y: layout.composerDecal.midY)
        }

        if images.isEmpty, renderError == nil {
          ProgressView("正在生成最终效果…")
            .controlSize(.small)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        if let renderError {
          VStack(spacing: 7) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(renderError).font(.caption).multilineTextAlignment(.center)
          }
          .padding(12)
          .background(.regularMaterial)
          .clipShape(RoundedRectangle(cornerRadius: 6))
          .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }
      .clipped()
    }
    .task(id: DesignerRenderedPreviewKey(draft: draft, variant: variant)) {
      await renderPreview()
    }
  }

  @ViewBuilder private func renderedImage(_ region: ThemeLayerRegion) -> some View {
    if let image = images[region] {
      DesignerRenderedArtwork(image: image, region: region)
    } else {
      Color.clear
    }
  }

  private func decoration(_ region: ThemeLayerRegion) -> ThemeDecorationPresentation {
    let settings = variant == .wide ? draft.variantSettings.wide : draft.variantSettings.compact
    return region == .homeHeaderBadge ? settings.homeHeaderBadge : settings.composerCornerDecal
  }

  @MainActor
  private func renderPreview() async {
    images = [:]
    renderError = nil
    do {
      try await Task.sleep(for: .milliseconds(180))
      try Task.checkCancellation()
      let source = draft
      let currentVariant = variant
      let renderTask = Task.detached(priority: .userInitiated) {
        let renderer = ThemeCompositionRenderer()
        var result: [ThemeLayerRegion: CGImage] = [:]
        for region in ThemeLayerRegion.allCases {
          // The task canvas owns this route's final preview. Rendering it here
          // would do work for an image that the home canvas never displays.
          if region == .taskBackground { continue }
          try Task.checkCancellation()
          let hasLayer = ThemeCompositionRenderer.hasRenderableLayers(
            in: source.composition,
            variant: currentVariant,
            region: region
          )
          if region.requiresVisibleLayerForOutput && !hasLayer { continue }
          result[region] = try renderer.previewImage(
            for: source,
            variant: currentVariant,
            region: region,
            maximumPixelSize: 1200,
            cancellationCheck: { try Task.checkCancellation() }
          )
          try Task.checkCancellation()
        }
        return result
      }
      let rendered = try await withTaskCancellationHandler {
        try await renderTask.value
      } onCancel: {
        renderTask.cancel()
      }
      try Task.checkCancellation()
      images = rendered
    } catch is CancellationError {
      return
    } catch {
      guard !Task.isCancelled else { return }
      renderError = error.localizedDescription
    }
  }
}

private struct DesignerRenderedArtwork: View {
  let image: CGImage
  let region: ThemeLayerRegion

  var body: some View {
    GeometryReader { proxy in
      Image(decorative: image, scale: 1)
        .resizable()
        .aspectRatio(contentMode: region.supportsTransparency ? .fit : .fill)
        .frame(
          width: proxy.size.width,
          height: proxy.size.height,
          alignment: alignment
        )
        .clipped()
    }
  }

  private var alignment: Alignment {
    switch region {
    case .homeHeaderBadge: return .trailing
    case .composerCornerDecal: return .bottomTrailing
    default: return .center
    }
  }
}

private struct DesignerRenderedPreviewKey: Hashable {
  let draft: ThemeCompositionDraft
  let variant: ThemeLayoutVariant
}

private struct DesignerCanvasLayout {
  let size: CGSize
  let sidebar: CGRect
  let main: CGRect
  let header: CGRect
  let hero: CGRect
  let cards: CGRect
  let composer: CGRect
  let headerBadge: CGRect
  let composerDecal: CGRect
  let cardGap: CGFloat

  init(size: CGSize, draft: ThemeCompositionDraft, variant: ThemeLayoutVariant) {
    self.size = size
    let sidebarWidth = variant == .wide ? size.width * 0.18 : size.width * 0.20
    sidebar = CGRect(x: 0, y: 0, width: sidebarWidth, height: size.height)
    let availableMainWidth = size.width - sidebarWidth
    main = CGRect(x: sidebarWidth, y: 0, width: availableMainWidth, height: size.height)
    let headerHeight = max(24, size.height * 0.075)
    header = CGRect(x: main.minX, y: 0, width: main.width, height: headerHeight)
    let contentWidth = CGFloat(draft.components.layout.previewContentWidth(
      availableWidth: Double(availableMainWidth)
    ))
    let margin = max(4, availableMainWidth * CGFloat(draft.components.layout.outerMargin / 1_320))
    let heroWidth = max(1, min(contentWidth, availableMainWidth - margin * 2))
    let normalizedHeroHeight = CGFloat(draft.components.layout.heroHeight / 900)
    let heroHeight = min(size.height * (variant == .wide ? 0.50 : 0.43), max(size.height * 0.26, size.height * normalizedHeroHeight))
    hero = CGRect(
      x: main.midX - heroWidth / 2,
      y: header.maxY + margin * 0.45,
      width: heroWidth,
      height: heroHeight
    )
    cardGap = max(4, min(14, CGFloat(draft.components.layout.cardGap / 2)))
    let cardHeight = max(48, size.height * (variant == .wide ? 0.19 : 0.16))
    let overlap = min(hero.height * 0.38, CGFloat(draft.components.layout.cardOverlap / 180) * hero.height)
    cards = CGRect(
      x: hero.minX + margin * 0.55,
      y: hero.maxY - overlap - cardHeight * 0.30,
      width: hero.width - margin * 1.1,
      height: cardHeight
    )
    let composerHeight = max(50, size.height * 0.15)
    composer = CGRect(
      x: hero.minX + margin * 0.5,
      y: size.height - composerHeight - margin * 0.75,
      width: hero.width - margin,
      height: composerHeight
    )
    headerBadge = CGRect(
      x: hero.minX,
      y: header.minY,
      width: hero.width,
      height: max(header.height * 1.8, size.height * 0.10)
    )
    let decalWidth = min(composer.width * 0.34, size.width * 0.22)
    composerDecal = CGRect(
      x: composer.maxX - decalWidth * 0.78,
      y: composer.minY - composer.height * 0.58,
      width: decalWidth,
      height: composer.height * 1.58
    )
  }

  func rect(for region: ThemeLayerRegion) -> CGRect {
    switch region {
    case .homeBackground: return main
    case .homeHero: return hero
    case .suggestionCards: return cards
    case .composer: return composer
    case .sidebar: return sidebar
    case .homeHeaderBadge: return headerBadge
    case .composerCornerDecal: return composerDecal
    case .taskBackground: return main
    }
  }
}

private struct DesignerPlacedLayer: View {
  let layer: ThemeLayer
  let geometry: ThemeLayerGeometry
  let projection: ThemeCompositionPreviewProjection
  let isSelected: Bool
  let onSelect: () -> Void
  let onBeginContinuousEdit: () -> Void
  let onChangeGeometry: (ThemeLayerGeometry) -> Void
  let onEndContinuousEdit: () -> Void

  @State private var moveStart: ThemeLayerGeometry?
  @State private var resizeStart: ThemeLayerGeometry?
  @State private var rotationStart: ThemeLayerGeometry?

  var body: some View {
    let frame = layerFrame
    ZStack {
      layerContent
        .frame(width: frame.width, height: frame.height)
        .contentShape(Rectangle())
        .onTapGesture { if !layer.isBackground { onSelect() } }
        .gesture(moveGesture)

      if isSelected {
        Rectangle()
          .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
          .allowsHitTesting(false)
        if !layer.locked && !layer.isBackground {
          resizeHandle
          rotationHandle
        }
      }
    }
    .frame(width: frame.width, height: frame.height)
    .rotationEffect(.degrees(geometry.rotation))
    .position(x: frame.midX, y: frame.midY)
    .blendMode(layer.blend.swiftUIBlendMode)
    .opacity(layer.opacity)
    .shadow(
      color: .black.opacity(layer.shadow * 0.42),
      radius: CGFloat(2 + layer.shadow * 14),
      y: CGFloat(layer.shadow * 6)
    )
  }

  private var layerFrame: CGRect {
    projection.frame(for: geometry)
  }

  @ViewBuilder private var layerContent: some View {
    switch layer.type {
    case .image:
      DesignerLayerImage(path: layer.asset, crop: geometry.crop)
    case .text:
      DesignerTextLayerPreview(
        layer: layer,
        geometry: geometry,
        projection: projection
      )
    case .shape:
      DesignerShapeLayer(layer: layer, projection: projection)
    }
  }

  private var moveGesture: some Gesture {
    DragGesture(coordinateSpace: .named("designer-canvas"))
      .onChanged { value in
        guard !layer.locked, !layer.isBackground else { return }
        if moveStart == nil {
          moveStart = geometry
          onBeginContinuousEdit()
          onSelect()
        }
        guard var next = moveStart else { return }
        let delta = projection.normalizedDelta(value.translation)
        next.x += Double(delta.x)
        next.y += Double(delta.y)
        next.x = snap(next.x, size: next.width)
        next.y = snap(next.y, size: next.height)
        onChangeGeometry(next)
      }
      .onEnded { _ in
        guard moveStart != nil else { return }
        moveStart = nil
        onEndContinuousEdit()
      }
  }

  private var resizeHandle: some View {
    Circle()
      .fill(Color.accentColor)
      .overlay { Circle().stroke(Color.white, lineWidth: 1) }
      .frame(width: 12, height: 12)
      .position(x: layerFrame.width, y: layerFrame.height)
      .gesture(
        DragGesture(coordinateSpace: .named("designer-canvas"))
          .onChanged { value in
            if resizeStart == nil {
              resizeStart = geometry
              onBeginContinuousEdit()
            }
            guard var next = resizeStart else { return }
            let delta = projection.normalizedDelta(value.translation)
            next.width = max(0.001, min(2, next.width + Double(delta.x)))
            next.height = max(0.001, min(2, next.height + Double(delta.y)))
            onChangeGeometry(next)
          }
          .onEnded { _ in
            guard resizeStart != nil else { return }
            resizeStart = nil
            onEndContinuousEdit()
          }
      )
      .help("拖动缩放")
  }

  private var rotationHandle: some View {
    VStack(spacing: 0) {
      Circle()
        .fill(Color.accentColor)
        .overlay { Image(systemName: "arrow.clockwise").font(.system(size: 7)).foregroundStyle(.white) }
        .frame(width: 14, height: 14)
      Rectangle().fill(Color.accentColor).frame(width: 1, height: 10)
    }
    .position(x: layerFrame.width / 2, y: -7)
    .gesture(
      DragGesture(coordinateSpace: .named("designer-canvas"))
        .onChanged { value in
          if rotationStart == nil {
            rotationStart = geometry
            onBeginContinuousEdit()
          }
          guard var next = rotationStart else { return }
          next.rotation = max(-180, min(180, next.rotation + Double(value.translation.width * 0.7)))
          onChangeGeometry(next)
        }
        .onEnded { _ in
          guard rotationStart != nil else { return }
          rotationStart = nil
          onEndContinuousEdit()
        }
    )
    .help("拖动旋转")
  }

  private func snap(_ value: Double, size: Double) -> Double {
    let candidates = [0, 0.5 - size / 2, 1 - size]
    return candidates.first(where: { abs(value - $0) <= 0.015 }) ?? max(-0.5, min(1.5, value))
  }
}

private struct DesignerLayerImage: View {
  let path: String?
  let crop: ThemeLayerCrop?
  @State private var image: CGImage?

  var body: some View {
    GeometryReader { proxy in
      if let image {
        let visibleImage = ThemeCompositionRenderer.croppedImage(image, crop: crop)
        Image(decorative: visibleImage, scale: 1)
          .resizable()
          .aspectRatio(contentMode: .fill)
          .frame(width: proxy.size.width, height: proxy.size.height)
      } else {
        ZStack {
          Color.secondary.opacity(0.08)
          Image(systemName: "photo").foregroundStyle(.secondary)
        }
      }
    }
    .clipped()
    .task(id: path) {
      guard let path else { image = nil; return }
      image = await loadDesignerLayerImage(at: URL(fileURLWithPath: path))
    }
  }
}

private struct DesignerTextLayerPreview: View {
  let layer: ThemeLayer
  let geometry: ThemeLayerGeometry
  let projection: ThemeCompositionPreviewProjection

  @State private var image: CGImage?

  var body: some View {
    Group {
      if let image {
        Image(decorative: image, scale: 1)
          .resizable()
          .interpolation(.high)
          .aspectRatio(contentMode: .fill)
      } else {
        Color.clear
      }
    }
    .clipped()
    .task(id: previewKey) {
      await renderText()
    }
  }

  private var previewKey: DesignerTextLayerPreviewKey {
    DesignerTextLayerPreviewKey(
      layer: layer,
      geometry: geometry,
      referenceCanvasSize: projection.sourceSize,
      outputCanvasSize: projection.canvasRect.size
    )
  }

  @MainActor
  private func renderText() async {
    image = nil
    let source = layer
    let sourceGeometry = geometry
    let referenceCanvasSize = projection.sourceSize
    let outputCanvasSize = projection.canvasRect.size
    let task = Task.detached(priority: .userInitiated) {
      try ThemeCompositionRenderer().previewTextLayer(
        source,
        geometry: sourceGeometry,
        referenceCanvasSize: referenceCanvasSize,
        outputCanvasSize: outputCanvasSize,
        cancellationCheck: { try Task.checkCancellation() }
      )
    }
    do {
      let result = try await withTaskCancellationHandler {
        try await task.value
      } onCancel: {
        task.cancel()
      }
      guard !Task.isCancelled else { return }
      image = result
    } catch is CancellationError {
      return
    } catch {
      guard !Task.isCancelled else { return }
      image = nil
    }
  }
}

private struct DesignerTextLayerPreviewKey: Hashable {
  let id: String
  let text: String?
  let font: ThemeLayerFont?
  let color: String?
  let fontSize: Double?
  let alignment: ThemeLayerTextAlignment?
  let width: Double
  let height: Double
  let referenceWidth: CGFloat
  let referenceHeight: CGFloat
  let outputWidth: CGFloat
  let outputHeight: CGFloat

  init(
    layer: ThemeLayer,
    geometry: ThemeLayerGeometry,
    referenceCanvasSize: CGSize,
    outputCanvasSize: CGSize
  ) {
    id = layer.id
    text = layer.text
    font = layer.font
    color = layer.color
    fontSize = layer.fontSize
    alignment = layer.alignment
    width = geometry.width
    height = geometry.height
    referenceWidth = referenceCanvasSize.width
    referenceHeight = referenceCanvasSize.height
    outputWidth = outputCanvasSize.width
    outputHeight = outputCanvasSize.height
  }
}

private func loadDesignerLayerImage(at url: URL) async -> CGImage? {
  await withCheckedContinuation { continuation in
    DispatchQueue.global(qos: .userInitiated).async {
      guard let source = CGImageSourceCreateWithURL(url as CFURL, [
        kCGImageSourceShouldCache: false,
      ] as CFDictionary),
        let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: 1600,
          kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary)
      else {
        continuation.resume(returning: nil)
        return
      }
      continuation.resume(returning: image)
    }
  }
}

private struct DesignerShapeLayer: View {
  let layer: ThemeLayer
  let projection: ThemeCompositionPreviewProjection

  var body: some View {
    switch layer.shape ?? .rectangle {
    case .rectangle:
      Rectangle()
        .fill(Color(designerHex: layer.fill ?? "#FFFFFF"))
        .overlay {
          if let stroke = layer.stroke {
            Rectangle().stroke(Color(designerHex: stroke), lineWidth: lineWidth)
          }
        }
    case .ellipse:
      Ellipse()
        .fill(Color(designerHex: layer.fill ?? "#FFFFFF"))
        .overlay {
          if let stroke = layer.stroke {
            Ellipse().stroke(Color(designerHex: stroke), lineWidth: lineWidth)
          }
        }
    case .line:
      Rectangle()
        .fill(Color(designerHex: layer.stroke ?? "#20252B"))
        .frame(maxHeight: max(1, lineWidth))
    }
  }

  private var lineWidth: CGFloat {
    let reference = min(projection.sourceSize.width, projection.sourceSize.height)
    return max(1, CGFloat(layer.strokeWidth ?? 0.01) * reference) * projection.scale
  }
}

private struct DesignerNativeSidebar: View {
  let colors: ThemeColors
  let style: ThemeComponentStyle
  var artwork: CGImage? = nil
  var liveArtwork: AnyView? = nil

  var body: some View {
    ZStack {
      ZStack {
        Color(designerHex: colors.panel).opacity(style.surface.opacity)
        if let artwork {
          DesignerRenderedArtwork(image: artwork, region: .sidebar)
        }
        if let liveArtwork { liveArtwork }
      }
      .clipped()

      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("Codex")
            .font(.system(size: 13, weight: .semibold, design: .serif))
            .foregroundStyle(Color(designerHex: colors.accent))
          Spacer()
          Image(systemName: "magnifyingglass")
        }
        .padding(.bottom, 3)
        ForEach(["plus.square", "clock", "shippingbox", "square.grid.2x2", "point.3.connected.trianglepath.dotted"], id: \.self) { symbol in
          HStack(spacing: 7) {
            Image(systemName: symbol).frame(width: 15)
            Capsule()
              .fill(Color(designerHex: colors.text).opacity(0.40))
              .frame(width: 52, height: 4)
          }
        }
        Divider().opacity(0.45)
        ForEach(0..<6, id: \.self) { index in
          HStack(spacing: 7) {
            Image(systemName: index.isMultiple(of: 2) ? "folder" : "checkmark.circle")
              .frame(width: 15)
            Capsule()
              .fill(Color(designerHex: colors.muted).opacity(0.35))
              .frame(width: CGFloat(44 + index * 4), height: 3)
          }
        }
        Spacer()
        HStack(spacing: 7) {
          Circle().fill(Color(designerHex: colors.accent).opacity(0.55)).frame(width: 18, height: 18)
          Capsule().fill(Color(designerHex: colors.text).opacity(0.38)).frame(width: 48, height: 4)
          Spacer()
          Image(systemName: "gearshape")
        }
      }
      .padding(10)
      .allowsHitTesting(false)
    }
    .font(.system(size: 9))
    .foregroundStyle(Color(designerHex: colors.muted))
    .overlay(alignment: .trailing) {
      Rectangle()
        .fill(Color(designerHex: colors.line).opacity(style.surface.border))
        .frame(width: 1)
        .allowsHitTesting(false)
    }
    .shadow(color: .black.opacity(style.surface.shadow * 0.16), radius: 7, x: 3)
  }
}

private struct DesignerNativeHeader: View {
  let colors: ThemeColors

  var body: some View {
    HStack(spacing: 9) {
      Image(systemName: "chevron.left")
      Image(systemName: "chevron.right")
      Spacer()
      Image(systemName: "sidebar.right")
    }
    .font(.system(size: 8, weight: .medium))
    .foregroundStyle(Color(designerHex: colors.muted))
    .padding(.horizontal, 10)
    .background(Color(designerHex: colors.panel).opacity(0.55))
    .overlay(alignment: .bottom) { Divider().opacity(0.4) }
  }
}

private struct DesignerNativeSurface<Content: View>: View {
  let colors: ThemeColors
  let style: ThemeComponentStyle
  let cornerRadius: Double
  @ViewBuilder let content: Content

  var body: some View {
    content
      .background(surfaceFill)
      .overlay {
        RoundedRectangle(cornerRadius: cornerRadius)
          .stroke(
            Color(designerHex: colors.accent).opacity(0.12 + style.surface.border * 0.42),
            lineWidth: 0.5 + style.surface.border
          )
          .allowsHitTesting(false)
      }
      .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
      .shadow(
        color: Color(designerHex: colors.background).opacity(0.08 + style.surface.shadow * 0.20),
        radius: 3 + style.surface.shadow * 11,
        y: 2 + style.surface.shadow * 5
      )
  }

  @ViewBuilder private var surfaceFill: some View {
    switch style.surface.material {
    case .solid:
      Color(designerHex: colors.panel).opacity(style.surface.opacity)
    case .glass:
      Color(designerHex: colors.panel).opacity(style.surface.opacity * 0.86)
    case .crystal:
      LinearGradient(
        colors: [
          Color(designerHex: colors.panel).opacity(min(1, style.surface.opacity + 0.12)),
          Color(designerHex: colors.panelAlt).opacity(style.surface.opacity * 0.72),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )
    }
  }
}

private struct DesignerSuggestionCards: View {
  let colors: ThemeColors
  let style: ThemeComponentStyle
  let gap: CGFloat
  var artwork: CGImage? = nil
  var liveArtwork: AnyView? = nil

  var body: some View {
    HStack(spacing: gap) {
      ForEach(["chevron.left.forwardslash.chevron.right", "puzzlepiece", "checklist", "wrench.and.screwdriver"], id: \.self) { symbol in
        DesignerNativeSurface(colors: colors, style: style, cornerRadius: style.surface.cornerRadius) {
          ZStack {
            if let artwork {
              DesignerRenderedArtwork(image: artwork, region: .suggestionCards)
            }
            if let liveArtwork { liveArtwork }
            VStack(spacing: 7) {
              Circle()
                .fill(Color(designerHex: colors.accent).opacity(0.12))
                .overlay { Image(systemName: symbol).foregroundStyle(Color(designerHex: colors.accent)) }
                .frame(width: 26, height: 26)
              Capsule()
                .fill(Color(designerHex: colors.text).opacity(0.58))
                .frame(width: 46, height: 4)
              Capsule()
                .fill(Color(designerHex: colors.muted).opacity(0.38))
                .frame(width: 34, height: 3)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }
    }
  }
}

private struct DesignerComposerMock: View {
  let colors: ThemeColors
  let style: ThemeComponentStyle
  var artwork: CGImage? = nil
  var liveArtwork: AnyView? = nil

  var body: some View {
    DesignerNativeSurface(colors: colors, style: style, cornerRadius: style.surface.cornerRadius) {
      ZStack {
        if let artwork {
          DesignerRenderedArtwork(image: artwork, region: .composer)
        }
        if let liveArtwork { liveArtwork }
        VStack(spacing: 0) {
          HStack {
            Capsule()
              .fill(Color(designerHex: colors.muted).opacity(0.32))
              .frame(width: 88, height: 4)
            Spacer()
          }
          Spacer()
          HStack(spacing: 9) {
            Image(systemName: "plus")
            Capsule()
              .fill(Color(designerHex: colors.accent).opacity(0.12))
              .frame(width: 48, height: 14)
            Spacer()
            Image(systemName: "mic")
            Circle()
              .fill(Color(designerHex: colors.accent))
              .overlay { Image(systemName: "arrow.up").foregroundStyle(Color.white).font(.system(size: 7, weight: .bold)) }
              .frame(width: 18, height: 18)
          }
          .font(.system(size: 8))
          .foregroundStyle(Color(designerHex: colors.muted))
        }
        .padding(9)
        .allowsHitTesting(false)
      }
    }
  }
}

private struct DesignerTaskConversationMock: View {
  let colors: ThemeColors

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 8) {
        Circle()
          .fill(Color(designerHex: colors.accent).opacity(0.22))
          .frame(width: 18, height: 18)
        Capsule()
          .fill(Color(designerHex: colors.text).opacity(0.52))
          .frame(width: 96, height: 5)
      }
      ForEach(0..<4, id: \.self) { index in
        VStack(alignment: index.isMultiple(of: 2) ? .leading : .trailing, spacing: 5) {
          Capsule()
            .fill(Color(designerHex: index.isMultiple(of: 2) ? colors.panel : colors.accent)
              .opacity(index.isMultiple(of: 2) ? 0.72 : 0.18))
            .frame(width: CGFloat(130 + index * 22), height: 18)
          Capsule()
            .fill(Color(designerHex: colors.muted).opacity(0.26))
            .frame(width: CGFloat(84 + index * 13), height: 4)
        }
        .frame(maxWidth: .infinity, alignment: index.isMultiple(of: 2) ? .leading : .trailing)
      }
      Spacer()
    }
    .padding(16)
  }
}

private extension Color {
  init(designerHex: String) {
    let components = ThemeColorCodec.components(designerHex) ?? (red: 0.5, green: 0.5, blue: 0.5)
    self.init(red: components.red, green: components.green, blue: components.blue)
  }

  var designerHexString: String {
    guard let color = NSColor(self).usingColorSpace(.sRGB) else { return "#808080" }
    return String(
      format: "#%02X%02X%02X",
      Int((color.redComponent * 255).rounded()),
      Int((color.greenComponent * 255).rounded()),
      Int((color.blueComponent * 255).rounded())
    )
  }
}
