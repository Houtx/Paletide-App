import assert from "node:assert/strict";
import {
  validateThemeDocument,
  validateThemeEditorRequest,
  validateThemeEffects,
} from "../scripts/theme-schema.mjs";

const legacyTheme = {
  schemaVersion: 1,
  id: "custom-legacy",
  name: "Legacy",
  image: "background.jpg",
};
assert.equal(validateThemeDocument(legacyTheme), legacyTheme);

const effects = {
  artwork: { opacity: 0, brightness: 0.5, saturation: 2, blur: 16, scrim: 0.85 },
  surface: {
    material: "crystal", opacity: 0.35, blur: 30, border: 1, cornerRadius: 20, shadow: 0,
  },
  glow: { mode: "vivid", intensity: 1 },
  motion: { mode: "dynamic", intensity: 0 },
};
assert.deepEqual(validateThemeEffects(effects), effects);
assert.deepEqual(
  validateThemeEffects({ surface: { opacity: 0.64 }, motion: { mode: "subtle" } }),
  { surface: { opacity: 0.64 }, motion: { mode: "subtle" } },
  "Effect groups and their fields must remain optional for schemaVersion 1 themes.",
);

const completeTheme = {
  ...legacyTheme,
  artworks: {
    homeHero: {
      image: "hero.png",
      focusX: 0,
      focusY: 1,
      zoom: 3,
      effects: effects.artwork,
    },
    homeBackground: { image: "background.jpg" },
    taskBackground: { image: "task.webp" },
  },
  colors: {
    background: "#AABBCC",
    line: "rgba(54, 91, 203, .22)",
  },
  effects,
};
assert.equal(validateThemeDocument(completeTheme), completeTheme);
const partialEffectsTheme = {
  ...legacyTheme,
  effects: { surface: { opacity: 0.64 }, motion: { mode: "subtle" } },
  artworks: {
    homeHero: { image: "hero.png", effects: { opacity: 0.7 } },
  },
};
assert.equal(validateThemeDocument(partialEffectsTheme), partialEffectsTheme);

const invalidCases = [
  [{ colors: { unknown: "#112233" } }, /unknown field: unknown/],
  [{ colors: { accent: "#12345g" } }, /Theme config.colors.accent/],
  [{ effects: { unknown: {} } }, /unknown field: unknown/],
  [{ effects: { artwork: { opacity: 1.01 } } }, /effects.artwork.opacity/],
  [{ effects: { artwork: { brightness: Number.NaN } } }, /effects.artwork.brightness/],
  [{ effects: { artwork: { saturation: Number.POSITIVE_INFINITY } } }, /effects.artwork.saturation/],
  [{ effects: { surface: { material: "liquid" } } }, /effects.surface.material/],
  [{ effects: { surface: { opacity: 0.349 } } }, /effects.surface.opacity/],
  [{ effects: { surface: { blur: 30.01 } } }, /effects.surface.blur/],
  [{ effects: { surface: { cornerRadius: 7.99 } } }, /effects.surface.cornerRadius/],
  [{ effects: { glow: { mode: "pulse" } } }, /effects.glow.mode/],
  [{ effects: { motion: { intensity: -0.01 } } }, /effects.motion.intensity/],
  [{ artworks: { unknownRole: { image: "x.png" } } }, /unknown field: unknownRole/],
  [{ artworks: { homeHero: { image: "hero.png", unknown: true } } }, /unknown field: unknown/],
  [{ artworks: { homeHero: { image: "hero.png", effects: { unknown: 1 } } } }, /unknown field: unknown/],
  [{ artworks: { homeHero: { image: "hero.png", effects: effects.artwork } } }, /without root effects/],
];
for (const [patch, expected] of invalidCases) {
  assert.throws(() => validateThemeDocument({ ...legacyTheme, ...patch }), expected);
}

const sourceArtwork = {
  image: "/tmp/theme-source.png",
  focusX: 0.5,
  focusY: 0.5,
  zoom: 1,
  effects: effects.artwork,
};
const editorRequest = {
  schemaVersion: 1,
  operation: "create",
  apply: false,
  name: "Editor",
  appearance: "dark",
  safeArea: "left",
  taskMode: "ambient",
  colorsMode: "custom",
  effectsMode: "custom",
  artworks: {
    homeHero: sourceArtwork,
    homeBackground: sourceArtwork,
    taskBackground: sourceArtwork,
  },
  colors: { accent: "#AABBCC" },
  effects,
};
const normalizedRequest = validateThemeEditorRequest(editorRequest);
assert.equal(normalizedRequest.colors.accent, "#aabbcc");
assert.equal(normalizedRequest.apply, false);
const partialEffectsRequest = validateThemeEditorRequest({
  ...editorRequest,
  effects: { surface: { opacity: 0.64 }, motion: { mode: "subtle" } },
  artworks: {
    ...editorRequest.artworks,
    homeHero: { ...editorRequest.artworks.homeHero, effects: { opacity: 0.7 } },
  },
});
assert.deepEqual(partialEffectsRequest.effects, {
  surface: { opacity: 0.64 },
  motion: { mode: "subtle" },
});
assert.deepEqual(partialEffectsRequest.artworks.homeHero.effects, { opacity: 0.7 });
assert.throws(
  () => validateThemeEditorRequest({ ...editorRequest, unknown: true }),
  /unknown field: unknown/,
);
assert.throws(
  () => validateThemeEditorRequest({ ...editorRequest, libraryID: "custom-illegal" }),
  /must be omitted when creating/,
);
assert.throws(
  () => validateThemeEditorRequest({ ...editorRequest, operation: "update", libraryID: "preset-x" }),
  /must start with custom-/,
);
assert.throws(
  () => validateThemeEditorRequest({
    ...editorRequest,
    operation: "duplicate",
    libraryID: undefined,
  }),
  /libraryID/,
);
assert.throws(
  () => validateThemeEditorRequest({
    ...editorRequest,
    artworks: { ...editorRequest.artworks, taskBackground: undefined },
  }),
  /taskBackground.*required/,
);
assert.throws(
  () => validateThemeEditorRequest({
    ...editorRequest,
    colors: { accent: "rgba(1, 2, 3, .5)" },
  }),
  /#RRGGBB/,
);
assert.throws(
  () => validateThemeEditorRequest({ ...editorRequest, colorsMode: "auto" }),
  /colors.*must be omitted in auto mode/,
);
assert.throws(
  () => validateThemeEditorRequest({ ...editorRequest, effectsMode: "classic" }),
  /effects.*must be omitted in classic mode/,
);
assert.throws(
  () => validateThemeEditorRequest({
    ...editorRequest,
    colorsMode: "inherit",
    colors: undefined,
  }),
  /colors.*required/,
);
const preservedColors = validateThemeEditorRequest({
  ...editorRequest,
  colorsMode: "inherit",
  colors: { accent: "#112233", line: "rgba(1, 2, 3, .25)" },
});
assert.deepEqual(preservedColors.colors, { accent: "#112233", line: "rgba(1, 2, 3, .25)" });
assert.throws(
  () => validateThemeEditorRequest({
    ...editorRequest,
    effectsMode: "inherit",
    effects: undefined,
    artworks: Object.fromEntries(Object.entries(editorRequest.artworks).map(([role, artwork]) => [
      role,
      { ...artwork, effects: undefined },
    ])),
  }),
  /cannot inherit when creating/,
);

const hashName = `art-${"a".repeat(64)}.png`;
const geometry = {
  x: 0.1,
  y: 0.2,
  width: 0.5,
  height: 0.6,
  rotation: -12,
  crop: { x: 0.1, y: 0.1, width: 0.8, height: 0.8 },
};
const variant = {
  artworks: {
    homeHero: { image: hashName, focusX: 0.5, focusY: 0.5, zoom: 1 },
    homeBackground: { image: hashName },
    suggestionCards: { image: hashName },
    composer: { image: hashName },
    sidebar: { image: hashName },
  },
  decorations: {
    homeHeaderBadge: { image: hashName, opacity: 0.8, motion: "float" },
    composerCornerDecal: { image: hashName, motion: "pulse" },
  },
};
const components = {
  layout: {
    heroHeight: 380,
    contentWidth: 1080,
    outerMargin: 32,
    cardGap: 16,
    cardOverlap: 24,
  },
  homeHero: { surface: { material: "glass", opacity: 0.8 }, glow: { mode: "vivid", intensity: 0.7 } },
  suggestionCards: { surface: { cornerRadius: 16 }, glow: { mode: "soft" } },
  composer: { surface: { blur: 20 }, glow: { intensity: 0.4 } },
  sidebar: { surface: { shadow: 0.25 }, glow: { mode: "off" } },
};
const layers = [
  {
    id: "portrait",
    type: "image",
    region: "homeHero",
    asset: hashName,
    background: true,
    wide: geometry,
    compact: { ...geometry, hidden: true },
    opacity: 0.9,
    blend: "screen",
    shadow: 0.6,
  },
  {
    id: "signature",
    type: "text",
    region: "homeHeaderBadge",
    text: "Paletide",
    font: "serif",
    color: "#aabbcc",
    fontSize: 0.12,
    alignment: "center",
    wide: geometry,
    compact: geometry,
  },
  {
    id: "frame",
    type: "shape",
    region: "composerCornerDecal",
    shape: "rectangle",
    fill: "#112233",
    stroke: "#ddeeff",
    strokeWidth: 0.01,
    wide: geometry,
    compact: geometry,
  },
];
const compositionTheme = {
  schemaVersion: 2,
  kind: "composition",
  id: "custom-designer",
  name: "Designer",
  image: hashName,
  appearance: "dark",
  art: { safeArea: "center", taskMode: "ambient" },
  artworks: {
    homeHero: variant.artworks.homeHero,
    homeBackground: variant.artworks.homeBackground,
    taskBackground: { image: hashName },
  },
  colors: { accent: "#aabbcc" },
  effects: { motion: { mode: "subtle", intensity: 0.4 } },
  variants: { wide: variant, compact: variant },
  components,
  composition: { template: "portraitPoster", layers },
};
assert.equal(validateThemeDocument(compositionTheme), compositionTheme);
const compositionWithoutOptionalContainerArt = structuredClone(compositionTheme);
for (const layout of ["wide", "compact"]) {
  delete compositionWithoutOptionalContainerArt.variants[layout].artworks.suggestionCards;
  delete compositionWithoutOptionalContainerArt.variants[layout].artworks.composer;
  delete compositionWithoutOptionalContainerArt.variants[layout].artworks.sidebar;
}
assert.equal(
  validateThemeDocument(compositionWithoutOptionalContainerArt),
  compositionWithoutOptionalContainerArt,
  "Older v2 themes may omit all optional native-container artwork.",
);
const compositionThemeWithTaskSource = {
  ...structuredClone(compositionTheme),
  taskBackground: {
    image: hashName,
    focusX: 0.25,
    focusY: 0.75,
    zoom: 1.5,
    effects: { brightness: 0.9, saturation: 1.2 },
  },
};
assert.equal(validateThemeDocument(compositionThemeWithTaskSource), compositionThemeWithTaskSource);

const taskPageLayers = structuredClone(compositionTheme);
const taskImageLayer = structuredClone(layers[0]);
taskImageLayer.id = "task-image";
taskImageLayer.region = "taskBackground";
delete taskImageLayer.background;
const taskTextLayer = structuredClone(layers[1]);
taskTextLayer.id = "task-text";
taskTextLayer.region = "taskBackground";
const taskShapeLayer = structuredClone(layers[2]);
taskShapeLayer.id = "task-shape";
taskShapeLayer.region = "taskBackground";
taskPageLayers.composition.layers = [taskImageLayer, taskTextLayer, taskShapeLayer];
assert.equal(
  validateThemeDocument(taskPageLayers),
  taskPageLayers,
  "Persisted v2 themes may compose image, text, and shape layers on the task page.",
);
const hiddenTaskBackgroundTheme = structuredClone(taskPageLayers);
hiddenTaskBackgroundTheme.composition.taskBackgroundHidden = true;
assert.equal(
  validateThemeDocument(hiddenTaskBackgroundTheme),
  hiddenTaskBackgroundTheme,
  "A v2 composition may hide its source task background while retaining task-page layers.",
);

for (const [mutate, expected] of [
  [(theme) => { theme.unknown = true; }, /unknown field: unknown/],
  [(theme) => { theme.kind = "standard"; }, /schemaVersion or kind/],
  [(theme) => { theme.components.layout.heroHeight = 259; }, /heroHeight/],
  [(theme) => { theme.components.hero = {}; }, /unknown field: hero/],
  [(theme) => { theme.composition.layers[0].wide.x = Number.NaN; }, /wide\.x/],
  [(theme) => { theme.composition.taskBackgroundHidden = "yes"; }, /taskBackgroundHidden/],
  [(theme) => { theme.composition.layers[0].asset = "portrait.png"; }, /content-hashed/],
  [(theme) => { theme.composition.layers[1].background = true; }, /only for image layers/],
  [(theme) => {
    theme.composition.layers[0].region = "homeHeaderBadge";
    theme.composition.layers[0].background = true;
  }, /not supported by this layer region/],
  [(theme) => {
    theme.composition.layers[0].region = "taskBackground";
    theme.composition.layers[0].background = true;
  }, /not supported by this layer region/],
  [(theme) => { theme.composition.layers[1].asset = hashName; }, /not allowed for text/],
  [(theme) => { theme.composition.layers[2].fill = undefined; theme.composition.layers[2].stroke = undefined; }, /define fill or stroke/],
  [(theme) => { theme.composition.layers.push({ ...theme.composition.layers[0] }); }, /must be unique/],
  [(theme) => { theme.variants.compact.decorations.homeHeaderBadge.motion = "spin"; }, /motion/],
]) {
  const candidate = structuredClone(compositionTheme);
  mutate(candidate);
  assert.throws(() => validateThemeDocument(candidate), expected);
}

const tooManyLayers = structuredClone(compositionTheme);
tooManyLayers.composition.layers = Array.from({ length: 21 }, (_, index) => ({
  ...structuredClone(layers[2]),
  id: `shape-${index}`,
}));
assert.throws(() => validateThemeDocument(tooManyLayers), /at most 20 layers/);

const tooManyAssets = structuredClone(compositionTheme);
tooManyAssets.composition.layers = Array.from({ length: 13 }, (_, index) => ({
  ...structuredClone(layers[0]),
  id: `image-${index}`,
  asset: `art-${index.toString(16).padStart(64, "0")}.png`,
}));
assert.throws(() => validateThemeDocument(tooManyAssets), /at most 12 unique image assets/);

const sourcePath = "/tmp/designer-source.png";
const sourceVariant = structuredClone(variant);
for (const artwork of Object.values(sourceVariant.artworks)) artwork.image = sourcePath;
for (const decoration of Object.values(sourceVariant.decorations)) decoration.image = sourcePath;
const compositionRequest = {
  schemaVersion: 2,
  kind: "composition",
  operation: "create",
  apply: false,
  name: "Designer request",
  appearance: "dark",
  art: { safeArea: "center", taskMode: "ambient" },
  artworks: {
    homeHero: { ...sourceVariant.artworks.homeHero },
    homeBackground: { ...sourceVariant.artworks.homeBackground },
    taskBackground: {
      image: sourcePath,
      focusX: 0.5,
      focusY: 0.5,
      zoom: 1,
      effects: { opacity: 1, brightness: 1, saturation: 1, blur: 0, scrim: 0 },
    },
  },
  colors: { accent: "#AABBCC" },
  effects: compositionTheme.effects,
  variants: { wide: sourceVariant, compact: sourceVariant },
  components,
  taskBackground: {
    image: sourcePath,
    focusX: 0.25,
    focusY: 0.75,
    zoom: 1.5,
    effects: { brightness: 0.9, saturation: 1.2 },
  },
  composition: {
    template: "portraitPoster",
    layers: layers.map((layer) => layer.type === "image" ? { ...layer, asset: sourcePath } : layer),
  },
};
const normalizedCompositionRequest = validateThemeEditorRequest(compositionRequest);
assert.equal(normalizedCompositionRequest.schemaVersion, 2);
assert.equal(normalizedCompositionRequest.colors.accent, "#aabbcc");
assert.equal(normalizedCompositionRequest.composition.layers[0].asset, sourcePath);
assert.equal(normalizedCompositionRequest.taskBackground.image, sourcePath);
assert.equal(normalizedCompositionRequest.variants.wide.artworks.suggestionCards.image, sourcePath);
const hiddenTaskBackgroundRequest = structuredClone(compositionRequest);
hiddenTaskBackgroundRequest.composition.taskBackgroundHidden = true;
assert.equal(
  validateThemeEditorRequest(hiddenTaskBackgroundRequest).composition.taskBackgroundHidden,
  true,
  "The editor request must preserve the explicit task-background visibility contract.",
);
for (const region of ["suggestionCards", "composer", "sidebar"]) {
  const regionRequest = structuredClone(compositionRequest);
  regionRequest.composition.layers[0].region = region;
  regionRequest.composition.layers[0].background = true;
  assert.doesNotThrow(
    () => validateThemeEditorRequest(regionRequest),
    `Image backgrounds must be accepted for the ${region} region.`,
  );
}
const taskLayerRequest = structuredClone(compositionRequest);
taskLayerRequest.composition.layers[0].region = "taskBackground";
delete taskLayerRequest.composition.layers[0].background;
assert.doesNotThrow(
  () => validateThemeEditorRequest(taskLayerRequest),
  "Task-page image layers must accept source image paths in editor requests.",
);
const missingRequiredVariantArtwork = structuredClone(compositionRequest);
missingRequiredVariantArtwork.variants.compact = structuredClone(
  missingRequiredVariantArtwork.variants.compact,
);
delete missingRequiredVariantArtwork.variants.compact.artworks.homeHero;
assert.throws(
  () => validateThemeEditorRequest(missingRequiredVariantArtwork),
  /variants\.compact\.artworks\.homeHero.*required/,
);
assert.throws(
  () => validateThemeEditorRequest({ ...compositionRequest, image: sourcePath }),
  /unknown field: image/,
);
const relativeCompositionRequest = structuredClone(compositionRequest);
relativeCompositionRequest.composition.layers[0].asset = hashName;
assert.throws(() => validateThemeEditorRequest(relativeCompositionRequest), /absolute path/);
const missingTaskBackgroundRequest = structuredClone(compositionRequest);
delete missingTaskBackgroundRequest.taskBackground;
assert.throws(() => validateThemeEditorRequest(missingTaskBackgroundRequest), /taskBackground.*required/);
const relativeTaskBackgroundRequest = structuredClone(compositionRequest);
relativeTaskBackgroundRequest.taskBackground.image = hashName;
assert.throws(() => validateThemeEditorRequest(relativeTaskBackgroundRequest), /absolute path/);
for (const mutate of [
  (request) => { request.artworks.taskBackground.focusX = 0.4; },
  (request) => { request.artworks.taskBackground.zoom = 1.1; },
  (request) => { request.artworks.taskBackground.effects.brightness = 0.9; },
  (request) => { delete request.artworks.taskBackground.effects.scrim; },
]) {
  const nonNeutralRuntimeTask = structuredClone(compositionRequest);
  mutate(nonNeutralRuntimeTask);
  assert.throws(
    () => validateThemeEditorRequest(nonNeutralRuntimeTask),
    /rendered output|rendered-output/,
  );
}

console.log("PASS: theme schema validates v1 effects and strict v2 compositions.");
