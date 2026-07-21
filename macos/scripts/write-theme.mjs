import fs from "node:fs/promises";
import path from "node:path";
import { randomUUID } from "node:crypto";
import { fileURLToPath } from "node:url";
import { validateThemeDocument } from "./theme-schema.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, "..");
const [mode, ...args] = process.argv.slice(2);
const MAX_IMAGE_BYTES = 16 * 1024 * 1024;
const MAX_TOTAL_IMAGE_BYTES = 32 * 1024 * 1024;

function valueFor(name, fallback = "") {
  const index = args.indexOf(`--${name}`);
  if (index < 0) return fallback;
  const value = args[index + 1];
  if (!value || value.startsWith("--")) throw new Error(`Missing value for --${name}`);
  return value;
}

function hasValue(name) {
  return args.includes(`--${name}`);
}

function validateHex(value, name) {
  if (!/^#[0-9a-f]{6}$/i.test(value)) throw new Error(`${name} must be a six-digit hex color.`);
  return value.toLowerCase();
}

function hexToRgba(hex, alpha) {
  const value = Number.parseInt(hex.slice(1), 16);
  return `rgba(${value >> 16}, ${(value >> 8) & 255}, ${value & 255}, ${alpha})`;
}

function validateChoice(value, name, choices) {
  if (!choices.includes(value)) throw new Error(`${name} must be one of: ${choices.join(", ")}.`);
  return value;
}

function validateUnit(value, name) {
  const parsed = Number(value);
  if (!Number.isFinite(parsed) || parsed < 0 || parsed > 1) {
    throw new Error(`${name} must be a number from 0 to 1.`);
  }
  return parsed;
}

function validateZoom(value, name) {
  const parsed = Number(value);
  if (!Number.isFinite(parsed) || parsed < 1 || parsed > 3) {
    throw new Error(`${name} must be a number from 1 to 3.`);
  }
  return parsed;
}

function validateText(value, name, maxLength, fallback) {
  if (/\p{Cc}|\u2028|\u2029/u.test(value)) {
    throw new Error(`${name} must be a single line without control characters.`);
  }
  const normalized = value.trim();
  return Array.from(normalized).slice(0, maxLength).join("") || fallback;
}

function validateId(value) {
  if (!/^[A-Za-z0-9_-]{1,80}$/.test(value)) {
    throw new Error("id may contain only letters, numbers, underscores, and hyphens (maximum 80 characters).");
  }
  return value;
}

function assertContainedPath(rootPath, candidatePath, label) {
  const relative = path.relative(rootPath, candidatePath);
  if (
    relative === ""
    || (!path.isAbsolute(relative) && relative !== ".." && !relative.startsWith(`..${path.sep}`))
  ) return;
  throw new Error(`${label} must stay inside the output directory.`);
}

async function atomicWrite(file, value) {
  await fs.mkdir(path.dirname(file), { recursive: true, mode: 0o700 });
  const temporary = `${file}.${process.pid}.${randomUUID()}.tmp`;
  try {
    await fs.writeFile(temporary, value, { mode: 0o600, flag: "wx" });
    await fs.rename(temporary, file);
    await fs.chmod(file, 0o600);
  } finally {
    await fs.rm(temporary, { force: true }).catch(() => {});
  }
}

const outputDir = path.resolve(valueFor("output-dir", path.join(root, "assets")));
const themePath = path.join(outputDir, "theme.json");

function isContainedPath(rootPath, candidatePath) {
  const relative = path.relative(rootPath, candidatePath);
  return (
    relative === ""
    || (!path.isAbsolute(relative) && relative !== ".." && !relative.startsWith(`..${path.sep}`))
  );
}

if (mode === "reset-demo") {
  const realRoot = await fs.realpath(root);
  const realOutput = await fs.realpath(outputDir).catch((error) => {
    if (error.code === "ENOENT") return null;
    throw error;
  });
  if (isContainedPath(root, outputDir) || (realOutput && isContainedPath(realRoot, realOutput))) {
    throw new Error("Refusing to delete project files; pass a user --output-dir.");
  }
  await fs.rm(outputDir, { recursive: true, force: true });
  console.log("Restored the bundled abstract demo preset.");
  process.exit(0);
}

if (mode !== "custom") {
  throw new Error("Usage: write-theme.mjs custom [options] | reset-demo --output-dir <dir>");
}

const canonicalOutputDir = await fs.realpath(outputDir);

async function validateImage(value, name) {
  const image = path.basename(value);
  if (/\p{Cc}|\u2028|\u2029/u.test(image)) {
    throw new Error(`${name} must be a single-line filename without control characters.`);
  }
  if (image !== value || image === "." || image === "..") {
    throw new Error(`${name} must be a filename inside the output directory.`);
  }
  if (!/\.(?:png|jpe?g|webp)$/i.test(image)) {
    throw new Error(`${name} must be a PNG, JPEG, or WebP filename.`);
  }
  const imagePath = await fs.realpath(path.join(canonicalOutputDir, image));
  assertContainedPath(canonicalOutputDir, imagePath, name);
  const imageStat = await fs.stat(imagePath);
  if (!imageStat.isFile() || imageStat.size < 1 || imageStat.size > MAX_IMAGE_BYTES) {
    throw new Error(`${name} must be non-empty and no larger than 16 MB.`);
  }
  return { image, imagePath, size: imageStat.size };
}

const requestedImage = valueFor("image", "background.jpg");
const rootImage = await validateImage(requestedImage, "image");
const image = rootImage.image;

const artworkOptions = [
  ["homeHero", "home-hero"],
  ["homeBackground", "home-background"],
  ["taskBackground", "task-background"],
];
const artworks = {};
for (const [role, option] of artworkOptions) {
  const hasImage = hasValue(`${option}-image`);
  const hasFocusX = hasValue(`${option}-focus-x`);
  const hasFocusY = hasValue(`${option}-focus-y`);
  const hasZoom = hasValue(`${option}-zoom`);
  if (!hasImage && (hasFocusX || hasFocusY || hasZoom)) {
    throw new Error(`${option} crop settings require --${option}-image.`);
  }
  if (!hasImage) continue;
  const validated = await validateImage(valueFor(`${option}-image`), `${option}-image`);
  artworks[role] = { image: validated.image };
  if (hasFocusX) artworks[role].focusX = validateUnit(valueFor(`${option}-focus-x`), `${option}-focus-x`);
  if (hasFocusY) artworks[role].focusY = validateUnit(valueFor(`${option}-focus-y`), `${option}-focus-y`);
  if (hasZoom) artworks[role].zoom = validateZoom(valueFor(`${option}-zoom`), `${option}-zoom`);
}
if (Object.keys(artworks).length && !artworks.homeBackground) {
  throw new Error("Layered themes require --home-background-image for the legacy root image fallback.");
}
if (artworks.homeBackground && image !== artworks.homeBackground.image) {
  throw new Error("image must match home-background-image for a layered theme.");
}

const uniqueImages = new Map([[rootImage.imagePath, rootImage.size]]);
for (const artwork of Object.values(artworks)) {
  const validated = await validateImage(artwork.image, `${artwork.image} artwork`);
  uniqueImages.set(validated.imagePath, validated.size);
}
const totalImageBytes = [...uniqueImages.values()].reduce((total, size) => total + size, 0);
if (totalImageBytes > MAX_TOTAL_IMAGE_BYTES) {
  throw new Error("Prepared theme images must be no larger than 32 MB in total.");
}

const name = validateText(valueFor("name", "我的 Paletide 主题"), "name", 80, "我的 Paletide 主题");
const id = validateId(valueFor("id", `custom-${Date.now()}`));
const tagline = validateText(
  valueFor("tagline", "把喜欢的画面变成可交互的 Codex 工作台。"),
  "tagline",
  160,
  "把喜欢的画面变成可交互的 Codex 工作台。",
);
const quote = validateText(
  valueFor("quote", "MAKE SOMETHING WONDERFUL"),
  "quote",
  80,
  "MAKE SOMETHING WONDERFUL",
);
const appearance = validateChoice(valueFor("appearance", "auto"), "appearance", ["auto", "light", "dark"]);
const safeArea = validateChoice(valueFor("safe-area", "auto"), "safe-area", ["auto", "left", "right", "center", "none"]);
const taskMode = validateChoice(valueFor("task-mode", "auto"), "task-mode", ["auto", "ambient", "banner", "off"]);
const focusX = hasValue("focus-x") ? validateUnit(valueFor("focus-x"), "focus-x") : null;
const focusY = hasValue("focus-y") ? validateUnit(valueFor("focus-y"), "focus-y") : null;

const explicitColors = {};
if (hasValue("accent")) {
  explicitColors.accent = validateHex(valueFor("accent"), "accent");
  explicitColors.accentAlt = explicitColors.accent;
  explicitColors.line = hexToRgba(explicitColors.accent, 0.32);
}
if (hasValue("secondary")) explicitColors.secondary = validateHex(valueFor("secondary"), "secondary");
if (hasValue("highlight")) explicitColors.highlight = validateHex(valueFor("highlight"), "highlight");

const custom = {
  schemaVersion: 1,
  id,
  name: name || "我的 Paletide 主题",
  brandSubtitle: "PALETIDE",
  tagline: tagline || "把喜欢的画面变成可交互的 Codex 工作台。",
  projectPrefix: "选择项目 · ",
  projectLabel: "◉  选择项目",
  statusText: "PALETIDE ACTIVE",
  quote: quote || "MAKE SOMETHING WONDERFUL",
  image,
  appearance,
  art: {
    safeArea,
    taskMode,
  },
};

if (focusX !== null) custom.art.focusX = focusX;
if (focusY !== null) custom.art.focusY = focusY;
if (Object.keys(artworks).length) custom.artworks = artworks;
if (Object.keys(explicitColors).length) custom.colors = explicitColors;

validateThemeDocument(custom, "Generated theme config");
await atomicWrite(themePath, `${JSON.stringify(custom, null, 2)}\n`);
console.log(`Saved custom theme “${custom.name}”.`);
