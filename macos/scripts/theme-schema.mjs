import path from "node:path";

export const ARTWORK_ROLES = ["homeHero", "homeBackground", "taskBackground"];
export const COMPOSITION_REQUIRED_ARTWORK_ROLES = ["homeHero", "homeBackground"];
export const COMPOSITION_OPTIONAL_ARTWORK_ROLES = ["suggestionCards", "composer", "sidebar"];
export const COMPOSITION_ARTWORK_ROLES = [
  ...COMPOSITION_REQUIRED_ARTWORK_ROLES,
  ...COMPOSITION_OPTIONAL_ARTWORK_ROLES,
];
export const COMPOSITION_DECORATION_ROLES = ["homeHeaderBadge", "composerCornerDecal"];
export const COMPOSITION_VARIANTS = ["wide", "compact"];
export const MAX_COMPOSITION_LAYERS = 20;
export const MAX_COMPOSITION_IMAGE_ASSETS = 12;
export const COLOR_KEYS = [
  "background", "panel", "panelAlt", "accent", "accentAlt", "secondary",
  "highlight", "text", "muted", "line",
];

const CONTROL_PATTERN = /[\u0000-\u001f\u007f-\u009f\u2028\u2029]/u;
const ID_PATTERN = /^[A-Za-z0-9_-]{1,80}$/;
const CUSTOM_ID_PATTERN = /^custom-[A-Za-z0-9_-]{1,73}$/;
const IMAGE_EXTENSIONS = new Set([".png", ".jpg", ".jpeg", ".webp"]);
const HASHED_IMAGE_PATTERN = /^art-[0-9a-f]{64}\.(?:png|jpg|jpeg|webp)$/;

function fail(label, message) {
  throw new Error(`${label} ${message}`);
}

function plainObject(value, label) {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    fail(label, "must be an object.");
  }
  return value;
}

function knownKeys(value, keys, label) {
  const allowed = new Set(keys);
  const unknown = Object.keys(value).filter((key) => !allowed.has(key));
  if (unknown.length) fail(label, `contains unknown field: ${unknown[0]}.`);
}

function optionalChoice(value, choices, label) {
  if (value === undefined) return undefined;
  if (typeof value !== "string" || !choices.includes(value)) {
    fail(label, `must be one of: ${choices.join(", ")}.`);
  }
  return value;
}

function optionalNumber(value, minimum, maximum, label) {
  if (value === undefined) return undefined;
  if (typeof value !== "number" || !Number.isFinite(value) || value < minimum || value > maximum) {
    fail(label, `must be a finite number from ${minimum} to ${maximum}.`);
  }
  return value;
}

function optionalText(value, maximum, label) {
  if (value === undefined) return undefined;
  if (typeof value !== "string" || CONTROL_PATTERN.test(value)) {
    fail(label, "must be a single-line string without control characters.");
  }
  const normalized = value.trim();
  if (Array.from(normalized).length > maximum) fail(label, `must be at most ${maximum} characters.`);
  return normalized;
}

export function validateThemeID(value, label = "Theme id") {
  if (typeof value !== "string" || !ID_PATTERN.test(value)) {
    fail(label, "may contain only letters, numbers, underscores, and hyphens (maximum 80 characters).");
  }
  return value;
}

export function validateCustomThemeID(value, label = "Theme id") {
  validateThemeID(value, label);
  if (!CUSTOM_ID_PATTERN.test(value)) fail(label, "must start with custom-.");
  return value;
}

export function validateImageName(value, label = "Theme image") {
  if (typeof value !== "string" || !value || CONTROL_PATTERN.test(value)) {
    fail(label, "must be a filename without control characters.");
  }
  if (path.basename(value) !== value || value === "." || value === ".." || value === "theme.json") {
    fail(label, "must stay inside its theme directory.");
  }
  if (!IMAGE_EXTENSIONS.has(path.extname(value).toLowerCase())) {
    fail(label, "must be a PNG, JPEG, or WebP filename.");
  }
  return value;
}

export function validateHashedImageName(value, label = "Theme image") {
  validateImageName(value, label);
  if (!HASHED_IMAGE_PATTERN.test(value)) {
    fail(label, "must use an art-<sha256> content-hashed filename.");
  }
  return value;
}

function validateAbsoluteImagePath(value, label) {
  if (typeof value !== "string" || !path.isAbsolute(value) || CONTROL_PATTERN.test(value)) {
    fail(label, "must be an absolute path without control characters.");
  }
  return value;
}

function parseRgbChannel(value) {
  if (value.endsWith("%")) {
    const percentage = Number(value.slice(0, -1));
    return Number.isFinite(percentage) && percentage >= 0 && percentage <= 100;
  }
  const channel = Number(value);
  return Number.isInteger(channel) && channel >= 0 && channel <= 255;
}

function parseAlpha(value) {
  if (value.endsWith("%")) {
    const percentage = Number(value.slice(0, -1));
    return Number.isFinite(percentage) && percentage >= 0 && percentage <= 100;
  }
  const alpha = Number(value);
  return Number.isFinite(alpha) && alpha >= 0 && alpha <= 1;
}

export function validateColor(value, label = "Theme color", { hexOnly = false } = {}) {
  if (typeof value !== "string") fail(label, "must be an sRGB color string.");
  const normalized = value.trim();
  if (/^#[0-9a-f]{6}$/i.test(normalized)) return normalized.toLowerCase();
  if (!hexOnly) {
    const match = normalized.match(
      /^rgba?\(\s*([0-9]+(?:\.[0-9]+)?%?)\s*,\s*([0-9]+(?:\.[0-9]+)?%?)\s*,\s*([0-9]+(?:\.[0-9]+)?%?)(?:\s*,\s*((?:[0-9]*\.)?[0-9]+%?))?\s*\)$/i,
    );
    if (match && parseRgbChannel(match[1]) && parseRgbChannel(match[2])
      && parseRgbChannel(match[3]) && (match[4] === undefined || parseAlpha(match[4]))) {
      return normalized;
    }
  }
  fail(label, hexOnly
    ? "must be a six-digit #RRGGBB sRGB color."
    : "must be a six-digit hex, rgb(), or rgba() sRGB color.");
}

export function validateColors(value, label = "Theme colors", options = {}) {
  if (value === undefined) return undefined;
  const colors = plainObject(value, label);
  knownKeys(colors, COLOR_KEYS, label);
  const normalized = {};
  for (const [key, color] of Object.entries(colors)) {
    normalized[key] = validateColor(color, `${label}.${key}`, options);
  }
  return normalized;
}

function validateArtworkEffects(value, label) {
  if (value === undefined) return undefined;
  const effects = plainObject(value, label);
  knownKeys(effects, ["opacity", "brightness", "saturation", "blur", "scrim"], label);
  return compact({
    opacity: optionalNumber(effects.opacity, 0, 1, `${label}.opacity`),
    brightness: optionalNumber(effects.brightness, 0.5, 1.5, `${label}.brightness`),
    saturation: optionalNumber(effects.saturation, 0, 2, `${label}.saturation`),
    blur: optionalNumber(effects.blur, 0, 16, `${label}.blur`),
    scrim: optionalNumber(effects.scrim, 0, 0.85, `${label}.scrim`),
  });
}

function validateSurfaceEffects(value, label) {
  if (value === undefined) return undefined;
  const effects = plainObject(value, label);
  knownKeys(effects, ["material", "opacity", "blur", "border", "cornerRadius", "shadow"], label);
  return compact({
    material: optionalChoice(effects.material, ["solid", "glass", "crystal"], `${label}.material`),
    opacity: optionalNumber(effects.opacity, 0.35, 1, `${label}.opacity`),
    blur: optionalNumber(effects.blur, 0, 30, `${label}.blur`),
    border: optionalNumber(effects.border, 0, 1, `${label}.border`),
    cornerRadius: optionalNumber(effects.cornerRadius, 8, 20, `${label}.cornerRadius`),
    shadow: optionalNumber(effects.shadow, 0, 1, `${label}.shadow`),
  });
}

function validateGlowEffects(value, label) {
  if (value === undefined) return undefined;
  const effects = plainObject(value, label);
  knownKeys(effects, ["mode", "intensity"], label);
  return compact({
    mode: optionalChoice(effects.mode, ["off", "soft", "vivid"], `${label}.mode`),
    intensity: optionalNumber(effects.intensity, 0, 1, `${label}.intensity`),
  });
}

function validateMotionEffects(value, label) {
  if (value === undefined) return undefined;
  const effects = plainObject(value, label);
  knownKeys(effects, ["mode", "intensity"], label);
  return compact({
    mode: optionalChoice(effects.mode, ["off", "subtle", "dynamic"], `${label}.mode`),
    intensity: optionalNumber(effects.intensity, 0, 1, `${label}.intensity`),
  });
}

export function validateThemeEffects(value, label = "Theme effects") {
  if (value === undefined) return undefined;
  const effects = plainObject(value, label);
  knownKeys(effects, ["artwork", "surface", "glow", "motion"], label);
  return compact({
    artwork: validateArtworkEffects(effects.artwork, `${label}.artwork`),
    surface: validateSurfaceEffects(effects.surface, `${label}.surface`),
    glow: validateGlowEffects(effects.glow, `${label}.glow`),
    motion: validateMotionEffects(effects.motion, `${label}.motion`),
  });
}

function compact(value) {
  return Object.fromEntries(Object.entries(value).filter(([, item]) => item !== undefined));
}

function validatePersistedArtwork(value, label) {
  const artwork = plainObject(value, label);
  knownKeys(artwork, ["image", "focusX", "focusY", "zoom", "effects"], label);
  return compact({
    image: validateImageName(artwork.image, `${label}.image`),
    focusX: optionalNumber(artwork.focusX, 0, 1, `${label}.focusX`),
    focusY: optionalNumber(artwork.focusY, 0, 1, `${label}.focusY`),
    zoom: optionalNumber(artwork.zoom, 1, 3, `${label}.zoom`),
    effects: validateArtworkEffects(artwork.effects, `${label}.effects`),
  });
}

function validateV1ThemeDocument(value, label = "Theme config") {
  const theme = plainObject(value, label);
  if (theme.schemaVersion !== 1) fail(label, "has an unsupported schemaVersion.");
  validateImageName(theme.image, `${label}.image`);
  if (theme.id !== undefined) validateThemeID(theme.id, `${label}.id`);
  optionalText(theme.name, 80, `${label}.name`);
  optionalText(theme.brandSubtitle, 80, `${label}.brandSubtitle`);
  optionalText(theme.tagline, 160, `${label}.tagline`);
  optionalText(theme.projectPrefix, 80, `${label}.projectPrefix`);
  optionalText(theme.projectLabel, 80, `${label}.projectLabel`);
  optionalText(theme.statusText, 80, `${label}.statusText`);
  optionalText(theme.quote, 80, `${label}.quote`);
  optionalChoice(theme.appearance, ["auto", "light", "dark"], `${label}.appearance`);

  if (theme.art !== undefined) {
    const art = plainObject(theme.art, `${label}.art`);
    knownKeys(art, ["focusX", "focusY", "zoom", "safeArea", "taskMode"], `${label}.art`);
    optionalNumber(art.focusX, 0, 1, `${label}.art.focusX`);
    optionalNumber(art.focusY, 0, 1, `${label}.art.focusY`);
    optionalNumber(art.zoom, 1, 3, `${label}.art.zoom`);
    optionalChoice(art.safeArea, ["auto", "left", "right", "center", "none"], `${label}.art.safeArea`);
    optionalChoice(art.taskMode, ["auto", "ambient", "banner", "off"], `${label}.art.taskMode`);
  }

  if (theme.artworks !== undefined) {
    const artworks = plainObject(theme.artworks, `${label}.artworks`);
    knownKeys(artworks, ARTWORK_ROLES, `${label}.artworks`);
    for (const role of ARTWORK_ROLES) {
      if (artworks[role] !== undefined) validatePersistedArtwork(artworks[role], `${label}.artworks.${role}`);
    }
    if (theme.effects === undefined && ARTWORK_ROLES.some((role) => artworks[role]?.effects !== undefined)) {
      fail(`${label}.artworks`, "cannot define role effects without root effects.");
    }
  }
  validateColors(theme.colors, `${label}.colors`);
  validateThemeEffects(theme.effects, `${label}.effects`);
  return theme;
}

function optionalBoolean(value, label) {
  if (value === undefined) return undefined;
  if (typeof value !== "boolean") fail(label, "must be a boolean.");
  return value;
}

function requiredNumber(value, minimum, maximum, label) {
  const result = optionalNumber(value, minimum, maximum, label);
  if (result === undefined) fail(label, "is required.");
  return result;
}

function validateCompositionGeometry(value, label) {
  const geometry = plainObject(value, label);
  knownKeys(geometry, ["x", "y", "width", "height", "rotation", "hidden", "crop"], label);
  requiredNumber(geometry.x, -0.5, 1.5, `${label}.x`);
  requiredNumber(geometry.y, -0.5, 1.5, `${label}.y`);
  requiredNumber(geometry.width, 0.001, 2, `${label}.width`);
  requiredNumber(geometry.height, 0.001, 2, `${label}.height`);
  optionalNumber(geometry.rotation, -180, 180, `${label}.rotation`);
  optionalBoolean(geometry.hidden, `${label}.hidden`);
  if (geometry.crop !== undefined) {
    const crop = plainObject(geometry.crop, `${label}.crop`);
    knownKeys(crop, ["x", "y", "width", "height"], `${label}.crop`);
    const cropX = requiredNumber(crop.x, 0, 1, `${label}.crop.x`);
    const cropY = requiredNumber(crop.y, 0, 1, `${label}.crop.y`);
    const cropWidth = requiredNumber(crop.width, 0.01, 1, `${label}.crop.width`);
    const cropHeight = requiredNumber(crop.height, 0.01, 1, `${label}.crop.height`);
    if (cropX + cropWidth > 1 + Number.EPSILON) fail(`${label}.crop`, "must stay inside normalized bounds.");
    if (cropY + cropHeight > 1 + Number.EPSILON) fail(`${label}.crop`, "must stay inside normalized bounds.");
  }
  return geometry;
}

function validateCompositionLayer(value, label, { sourcePaths }) {
  const layer = plainObject(value, label);
  knownKeys(layer, [
    "id", "type", "region", "asset", "text", "font", "color", "fontSize", "alignment",
    "shape", "fill", "stroke", "strokeWidth", "wide", "compact", "visible", "locked",
    "opacity", "blend", "shadow", "background",
  ], label);
  validateThemeID(layer.id, `${label}.id`);
  const type = optionalChoice(layer.type, ["image", "text", "shape"], `${label}.type`);
  if (!type) fail(`${label}.type`, "is required.");
  const region = optionalChoice(layer.region, [
    "homeBackground", "homeHero", "suggestionCards", "composer", "sidebar",
    "homeHeaderBadge", "composerCornerDecal", "taskBackground",
  ], `${label}.region`);
  if (!region) fail(`${label}.region`, "is required.");
  validateCompositionGeometry(layer.wide, `${label}.wide`);
  validateCompositionGeometry(layer.compact, `${label}.compact`);
  optionalBoolean(layer.visible, `${label}.visible`);
  optionalBoolean(layer.locked, `${label}.locked`);
  optionalNumber(layer.opacity, 0, 1, `${label}.opacity`);
  optionalChoice(layer.blend, ["normal", "multiply", "screen", "overlay"], `${label}.blend`);
  optionalNumber(layer.shadow, 0, 1, `${label}.shadow`);
  optionalBoolean(layer.background, `${label}.background`);
  if (layer.background === true) {
    if (type !== "image") fail(`${label}.background`, "is allowed only for image layers.");
    if (!["homeBackground", "homeHero", "suggestionCards", "composer", "sidebar"].includes(region)) {
      fail(`${label}.background`, "is not supported by this layer region.");
    }
  }

  const rejectFields = (fields) => {
    for (const field of fields) {
      if (layer[field] !== undefined) fail(`${label}.${field}`, `is not allowed for ${type} layers.`);
    }
  };
  if (type === "image") {
    if (layer.asset === undefined) fail(`${label}.asset`, "is required for image layers.");
    if (sourcePaths) validateAbsoluteImagePath(layer.asset, `${label}.asset`);
    else validateHashedImageName(layer.asset, `${label}.asset`);
    rejectFields(["text", "font", "color", "fontSize", "alignment", "shape", "fill", "stroke", "strokeWidth"]);
  } else if (type === "text") {
    const text = optionalText(layer.text, 160, `${label}.text`);
    if (!text) fail(`${label}.text`, "must not be empty.");
    if (!optionalChoice(layer.font, ["sans", "rounded", "serif", "mono"], `${label}.font`)) {
      fail(`${label}.font`, "is required for text layers.");
    }
    validateColor(layer.color, `${label}.color`, { hexOnly: true });
    optionalNumber(layer.fontSize, 0.01, 0.5, `${label}.fontSize`);
    optionalChoice(layer.alignment, ["left", "center", "right"], `${label}.alignment`);
    rejectFields(["asset", "shape", "fill", "stroke", "strokeWidth"]);
  } else {
    const shape = optionalChoice(layer.shape, ["rectangle", "ellipse", "line"], `${label}.shape`);
    if (!shape) fail(`${label}.shape`, "is required for shape layers.");
    if (layer.fill !== undefined) validateColor(layer.fill, `${label}.fill`, { hexOnly: true });
    if (layer.stroke !== undefined) validateColor(layer.stroke, `${label}.stroke`, { hexOnly: true });
    if (layer.fill === undefined && layer.stroke === undefined) {
      fail(label, "shape layers must define fill or stroke.");
    }
    if (shape === "line" && layer.stroke === undefined) fail(`${label}.stroke`, "is required for line layers.");
    optionalNumber(layer.strokeWidth, 0, 0.1, `${label}.strokeWidth`);
    rejectFields(["asset", "text", "font", "color", "fontSize", "alignment"]);
  }
  return layer;
}

function validateComposition(value, label, { sourcePaths }) {
  const composition = plainObject(value, label);
  knownKeys(composition, ["template", "layers", "taskBackgroundHidden"], label);
  const template = optionalChoice(
    composition.template,
    ["blank", "portraitPoster", "neonStage", "paperJournal"],
    `${label}.template`,
  );
  if (!template) fail(`${label}.template`, "is required.");
  if (!Array.isArray(composition.layers)) fail(`${label}.layers`, "must be an array.");
  if (composition.layers.length > MAX_COMPOSITION_LAYERS) {
    fail(`${label}.layers`, `must contain at most ${MAX_COMPOSITION_LAYERS} layers.`);
  }
  const ids = new Set();
  const imageAssets = new Set();
  composition.layers.forEach((layer, index) => {
    const normalized = validateCompositionLayer(layer, `${label}.layers[${index}]`, { sourcePaths });
    if (ids.has(normalized.id)) fail(`${label}.layers[${index}].id`, "must be unique.");
    ids.add(normalized.id);
    if (normalized.type === "image") imageAssets.add(normalized.asset);
  });
  if (imageAssets.size > MAX_COMPOSITION_IMAGE_ASSETS) {
    fail(`${label}.layers`, `must reference at most ${MAX_COMPOSITION_IMAGE_ASSETS} unique image assets.`);
  }
  optionalBoolean(composition.taskBackgroundHidden, `${label}.taskBackgroundHidden`);
  return composition;
}

function validateCompositionDecoration(value, label, { sourcePaths }) {
  const decoration = plainObject(value, label);
  knownKeys(decoration, ["image", "opacity", "motion"], label);
  if (sourcePaths) validateAbsoluteImagePath(decoration.image, `${label}.image`);
  else validateHashedImageName(decoration.image, `${label}.image`);
  optionalNumber(decoration.opacity, 0, 1, `${label}.opacity`);
  optionalChoice(decoration.motion, ["off", "float", "pulse"], `${label}.motion`);
  return decoration;
}

function validateCompositionVariant(value, label, { sourcePaths }) {
  const variant = plainObject(value, label);
  knownKeys(variant, ["artworks", "decorations"], label);
  const artworks = plainObject(variant.artworks, `${label}.artworks`);
  knownKeys(artworks, COMPOSITION_ARTWORK_ROLES, `${label}.artworks`);
  for (const role of COMPOSITION_ARTWORK_ROLES) {
    if (artworks[role] === undefined) {
      if (COMPOSITION_REQUIRED_ARTWORK_ROLES.includes(role)) {
        fail(`${label}.artworks.${role}`, "is required.");
      }
      continue;
    }
    if (sourcePaths) validateSourceArtwork(artworks[role], `${label}.artworks.${role}`);
    else {
      validatePersistedArtwork(artworks[role], `${label}.artworks.${role}`);
      validateHashedImageName(artworks[role].image, `${label}.artworks.${role}.image`);
    }
  }
  if (variant.decorations !== undefined) {
    const decorations = plainObject(variant.decorations, `${label}.decorations`);
    knownKeys(decorations, COMPOSITION_DECORATION_ROLES, `${label}.decorations`);
    for (const role of COMPOSITION_DECORATION_ROLES) {
      if (decorations[role] !== undefined) {
        validateCompositionDecoration(decorations[role], `${label}.decorations.${role}`, { sourcePaths });
      }
    }
  }
  return variant;
}

function validateCompositionVariants(value, label, { sourcePaths }) {
  const variants = plainObject(value, label);
  knownKeys(variants, COMPOSITION_VARIANTS, label);
  for (const variant of COMPOSITION_VARIANTS) {
    if (variants[variant] === undefined) fail(`${label}.${variant}`, "is required.");
    validateCompositionVariant(variants[variant], `${label}.${variant}`, { sourcePaths });
  }
  return variants;
}

function validateComponentStyle(value, label) {
  const style = plainObject(value, label);
  knownKeys(style, ["surface", "glow"], label);
  validateSurfaceEffects(style.surface, `${label}.surface`);
  validateGlowEffects(style.glow, `${label}.glow`);
  return style;
}

function validateCompositionComponents(value, label) {
  const components = plainObject(value, label);
  knownKeys(components, ["layout", "homeHero", "suggestionCards", "composer", "sidebar"], label);
  const layout = plainObject(components.layout, `${label}.layout`);
  knownKeys(layout, ["heroHeight", "contentWidth", "outerMargin", "cardGap", "cardOverlap"], `${label}.layout`);
  requiredNumber(layout.heroHeight, 260, 520, `${label}.layout.heroHeight`);
  requiredNumber(layout.contentWidth, 840, 1320, `${label}.layout.contentWidth`);
  requiredNumber(layout.outerMargin, 16, 48, `${label}.layout.outerMargin`);
  requiredNumber(layout.cardGap, 8, 24, `${label}.layout.cardGap`);
  requiredNumber(layout.cardOverlap, 0, 96, `${label}.layout.cardOverlap`);
  for (const key of ["homeHero", "suggestionCards", "composer", "sidebar"]) {
    if (components[key] === undefined) fail(`${label}.${key}`, "is required.");
    validateComponentStyle(components[key], `${label}.${key}`);
  }
  return components;
}

function validateLegacyArt(value, label) {
  if (value === undefined) return;
  const art = plainObject(value, label);
  knownKeys(art, ["focusX", "focusY", "zoom", "safeArea", "taskMode"], label);
  optionalNumber(art.focusX, 0, 1, `${label}.focusX`);
  optionalNumber(art.focusY, 0, 1, `${label}.focusY`);
  optionalNumber(art.zoom, 1, 3, `${label}.zoom`);
  optionalChoice(art.safeArea, ["auto", "left", "right", "center", "none"], `${label}.safeArea`);
  optionalChoice(art.taskMode, ["auto", "ambient", "banner", "off"], `${label}.taskMode`);
}

function validateV2ThemeDocument(value, label) {
  const theme = plainObject(value, label);
  knownKeys(theme, [
    "schemaVersion", "kind", "id", "name", "brandSubtitle", "tagline", "projectPrefix",
    "projectLabel", "statusText", "quote", "image", "appearance", "art", "artworks",
    "colors", "effects", "variants", "components", "composition", "taskBackground",
  ], label);
  if (theme.schemaVersion !== 2 || theme.kind !== "composition") {
    fail(label, "has an unsupported schemaVersion or kind.");
  }
  validateThemeID(theme.id, `${label}.id`);
  const name = optionalText(theme.name, 80, `${label}.name`);
  if (!name) fail(`${label}.name`, "must not be empty.");
  for (const [key, maximum] of [
    ["brandSubtitle", 80], ["tagline", 160], ["projectPrefix", 80], ["projectLabel", 80],
    ["statusText", 80], ["quote", 80],
  ]) optionalText(theme[key], maximum, `${label}.${key}`);
  validateHashedImageName(theme.image, `${label}.image`);
  optionalChoice(theme.appearance, ["auto", "light", "dark"], `${label}.appearance`);
  validateLegacyArt(theme.art, `${label}.art`);
  const artworks = plainObject(theme.artworks, `${label}.artworks`);
  knownKeys(artworks, ARTWORK_ROLES, `${label}.artworks`);
  for (const role of ARTWORK_ROLES) {
    if (artworks[role] === undefined) fail(`${label}.artworks.${role}`, "is required.");
    validatePersistedArtwork(artworks[role], `${label}.artworks.${role}`);
    validateHashedImageName(artworks[role].image, `${label}.artworks.${role}.image`);
  }
  if (theme.image !== artworks.homeBackground.image) {
    fail(`${label}.image`, "must match artworks.homeBackground.image.");
  }
  validateColors(theme.colors, `${label}.colors`);
  validateThemeEffects(theme.effects, `${label}.effects`);
  validateCompositionVariants(theme.variants, `${label}.variants`, { sourcePaths: false });
  if (theme.variants.wide.artworks.homeHero.image !== artworks.homeHero.image
    || theme.variants.wide.artworks.homeBackground.image !== artworks.homeBackground.image) {
    fail(`${label}.variants.wide.artworks`, "must match the persisted wide fallback artworks.");
  }
  validateCompositionComponents(theme.components, `${label}.components`);
  validateComposition(theme.composition, `${label}.composition`, { sourcePaths: false });
  if (theme.taskBackground !== undefined) {
    validatePersistedArtwork(theme.taskBackground, `${label}.taskBackground`);
    validateHashedImageName(theme.taskBackground.image, `${label}.taskBackground.image`);
  }
  return theme;
}

export function validateThemeDocument(value, label = "Theme config") {
  if (value?.schemaVersion === 1) return validateV1ThemeDocument(value, label);
  if (value?.schemaVersion === 2) return validateV2ThemeDocument(value, label);
  fail(label, "has an unsupported schemaVersion.");
}

function validateSourceArtwork(value, label) {
  const artwork = plainObject(value, label);
  knownKeys(artwork, ["image", "focusX", "focusY", "zoom", "effects"], label);
  if (typeof artwork.image !== "string" || !path.isAbsolute(artwork.image) || CONTROL_PATTERN.test(artwork.image)) {
    fail(`${label}.image`, "must be an absolute path without control characters.");
  }
  return compact({
    image: artwork.image,
    focusX: optionalNumber(artwork.focusX, 0, 1, `${label}.focusX`),
    focusY: optionalNumber(artwork.focusY, 0, 1, `${label}.focusY`),
    zoom: optionalNumber(artwork.zoom, 1, 3, `${label}.zoom`),
    effects: validateArtworkEffects(artwork.effects, `${label}.effects`),
  });
}

function validateV1ThemeEditorRequest(value, label = "Theme editor request") {
  const request = plainObject(value, label);
  knownKeys(request, [
    "schemaVersion", "operation", "libraryID", "apply", "name", "appearance",
    "safeArea", "taskMode", "artworks", "colorsMode", "colors", "effectsMode", "effects",
  ], label);
  if (request.schemaVersion !== 1) fail(label, "has an unsupported schemaVersion.");
  const operation = optionalChoice(
    request.operation,
    ["create", "update", "duplicate"],
    `${label}.operation`,
  );
  if (!operation) fail(`${label}.operation`, "is required.");
  if (operation === "create") {
    if (request.libraryID !== undefined) fail(`${label}.libraryID`, "must be omitted when creating a theme.");
  } else {
    validateThemeID(request.libraryID, `${label}.libraryID`);
    if (operation === "update") validateCustomThemeID(request.libraryID, `${label}.libraryID`);
  }
  if (request.apply !== undefined && typeof request.apply !== "boolean") {
    fail(`${label}.apply`, "must be a boolean.");
  }
  const colorsMode = optionalChoice(
    request.colorsMode,
    ["inherit", "auto", "custom"],
    `${label}.colorsMode`,
  );
  const effectsMode = optionalChoice(
    request.effectsMode,
    ["inherit", "classic", "custom"],
    `${label}.effectsMode`,
  );
  if (!colorsMode) fail(`${label}.colorsMode`, "is required.");
  if (!effectsMode) fail(`${label}.effectsMode`, "is required.");
  if (operation === "create" && effectsMode === "inherit") {
    fail(`${label}.effectsMode`, "cannot inherit when creating a theme.");
  }
  const preservesBundledColors = operation === "create" && colorsMode === "inherit";
  if ((colorsMode === "custom" || preservesBundledColors) && request.colors === undefined) {
    fail(`${label}.colors`, "is required in custom mode.");
  }
  if (colorsMode !== "custom" && !preservesBundledColors && request.colors !== undefined) {
    fail(`${label}.colors`, `must be omitted in ${colorsMode} mode.`);
  }
  if (effectsMode === "custom" && request.effects === undefined) {
    fail(`${label}.effects`, "is required in custom mode.");
  }
  if (effectsMode !== "custom" && request.effects !== undefined) {
    fail(`${label}.effects`, `must be omitted in ${effectsMode} mode.`);
  }
  const name = optionalText(request.name, 80, `${label}.name`);
  if (!name) fail(`${label}.name`, "must not be empty.");
  const artworks = plainObject(request.artworks, `${label}.artworks`);
  knownKeys(artworks, ARTWORK_ROLES, `${label}.artworks`);
  const normalizedArtworks = {};
  for (const role of ARTWORK_ROLES) {
    if (artworks[role] === undefined) fail(`${label}.artworks.${role}`, "is required.");
    normalizedArtworks[role] = validateSourceArtwork(artworks[role], `${label}.artworks.${role}`);
    if (effectsMode !== "custom" && normalizedArtworks[role].effects !== undefined) {
      fail(
        `${label}.artworks.${role}.effects`,
        `must be omitted in ${effectsMode} mode.`,
      );
    }
  }
  return {
    schemaVersion: 1,
    operation,
    ...(request.libraryID === undefined ? {} : { libraryID: request.libraryID }),
    apply: request.apply ?? true,
    name,
    colorsMode,
    effectsMode,
    appearance: optionalChoice(request.appearance, ["auto", "light", "dark"], `${label}.appearance`) ?? "auto",
    safeArea: optionalChoice(
      request.safeArea,
      ["auto", "left", "right", "center", "none"],
      `${label}.safeArea`,
    ) ?? "auto",
    taskMode: optionalChoice(
      request.taskMode,
      ["auto", "ambient", "banner", "off"],
      `${label}.taskMode`,
    ) ?? "auto",
    artworks: normalizedArtworks,
    ...((colorsMode !== "custom" && !preservesBundledColors) ? {} : {
      colors: validateColors(request.colors, `${label}.colors`, {
        hexOnly: !preservesBundledColors,
      }),
    }),
    ...(effectsMode !== "custom" ? {} : {
      effects: validateThemeEffects(request.effects, `${label}.effects`),
    }),
  };
}

function validateSourceArtworkSet(value, label) {
  const artworks = plainObject(value, label);
  knownKeys(artworks, ARTWORK_ROLES, label);
  const normalized = {};
  for (const role of ARTWORK_ROLES) {
    if (artworks[role] === undefined) fail(`${label}.${role}`, "is required.");
    normalized[role] = validateSourceArtwork(artworks[role], `${label}.${role}`);
  }
  return normalized;
}

function validateNeutralRenderedTaskArtwork(value, label) {
  const artwork = validateSourceArtwork(value, label);
  for (const [key, expected] of [["focusX", 0.5], ["focusY", 0.5], ["zoom", 1]]) {
    if (artwork[key] !== expected) fail(`${label}.${key}`, `must be ${expected} for rendered output.`);
  }
  const effects = artwork.effects;
  if (!effects) fail(`${label}.effects`, "must define neutral rendered-output effects.");
  for (const [key, expected] of Object.entries({
    opacity: 1,
    brightness: 1,
    saturation: 1,
    blur: 0,
    scrim: 0,
  })) {
    if (effects[key] !== expected) fail(`${label}.effects.${key}`, `must be ${expected} for rendered output.`);
  }
  return artwork;
}

function validateV2ThemeEditorRequest(value, label) {
  const request = plainObject(value, label);
  knownKeys(request, [
    "schemaVersion", "kind", "operation", "libraryID", "apply", "name", "brandSubtitle",
    "tagline", "projectPrefix", "projectLabel", "statusText", "quote", "appearance", "art",
    "artworks", "colors", "effects", "variants", "components", "composition", "taskBackground",
  ], label);
  if (request.schemaVersion !== 2 || request.kind !== "composition") {
    fail(label, "has an unsupported schemaVersion or kind.");
  }
  const operation = optionalChoice(request.operation, ["create", "update", "duplicate"], `${label}.operation`);
  if (!operation) fail(`${label}.operation`, "is required.");
  if (operation === "create") {
    if (request.libraryID !== undefined) fail(`${label}.libraryID`, "must be omitted when creating a theme.");
  } else {
    validateThemeID(request.libraryID, `${label}.libraryID`);
    if (operation === "update") validateCustomThemeID(request.libraryID, `${label}.libraryID`);
  }
  if (request.apply !== undefined && typeof request.apply !== "boolean") {
    fail(`${label}.apply`, "must be a boolean.");
  }
  const name = optionalText(request.name, 80, `${label}.name`);
  if (!name) fail(`${label}.name`, "must not be empty.");
  const metadata = {};
  for (const [key, maximum] of [
    ["brandSubtitle", 80], ["tagline", 160], ["projectPrefix", 80], ["projectLabel", 80],
    ["statusText", 80], ["quote", 80],
  ]) {
    const normalized = optionalText(request[key], maximum, `${label}.${key}`);
    if (normalized !== undefined) metadata[key] = normalized;
  }
  const appearance = optionalChoice(request.appearance, ["auto", "light", "dark"], `${label}.appearance`) ?? "auto";
  validateLegacyArt(request.art, `${label}.art`);
  const artworks = validateSourceArtworkSet(request.artworks, `${label}.artworks`);
  artworks.taskBackground = validateNeutralRenderedTaskArtwork(
    request.artworks.taskBackground,
    `${label}.artworks.taskBackground`,
  );
  validateColors(request.colors, `${label}.colors`);
  validateThemeEffects(request.effects, `${label}.effects`);
  validateCompositionVariants(request.variants, `${label}.variants`, { sourcePaths: true });
  if (request.variants.wide.artworks.homeHero.image !== artworks.homeHero.image
    || request.variants.wide.artworks.homeBackground.image !== artworks.homeBackground.image) {
    fail(`${label}.variants.wide.artworks`, "must match the wide fallback artwork sources.");
  }
  validateCompositionComponents(request.components, `${label}.components`);
  validateComposition(request.composition, `${label}.composition`, { sourcePaths: true });
  if (request.taskBackground === undefined) fail(`${label}.taskBackground`, "is required.");
  const taskBackground = validateSourceArtwork(request.taskBackground, `${label}.taskBackground`);
  return {
    schemaVersion: 2,
    kind: "composition",
    operation,
    ...(request.libraryID === undefined ? {} : { libraryID: request.libraryID }),
    apply: request.apply ?? true,
    name,
    ...metadata,
    appearance,
    ...(request.art === undefined ? {} : { art: request.art }),
    artworks,
    ...(request.colors === undefined ? {} : {
      colors: validateColors(request.colors, `${label}.colors`),
    }),
    ...(request.effects === undefined ? {} : {
      effects: validateThemeEffects(request.effects, `${label}.effects`),
    }),
    variants: request.variants,
    components: request.components,
    composition: request.composition,
    taskBackground,
  };
}

export function validateThemeEditorRequest(value, label = "Theme editor request") {
  if (value?.schemaVersion === 1) return validateV1ThemeEditorRequest(value, label);
  if (value?.schemaVersion === 2) return validateV2ThemeEditorRequest(value, label);
  fail(label, "has an unsupported schemaVersion.");
}
