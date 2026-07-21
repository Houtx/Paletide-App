import fs from "node:fs/promises";
import { constants as fsConstants } from "node:fs";
import { createHash } from "node:crypto";
import path from "node:path";
import { readImageMetadata } from "./image-metadata.mjs";
import {
  ARTWORK_ROLES,
  COMPOSITION_ARTWORK_ROLES,
  COMPOSITION_DECORATION_ROLES,
  COMPOSITION_VARIANTS,
  validateThemeDocument,
} from "./theme-schema.mjs";

const [sourceDirArg, stageDirArg] = process.argv.slice(2);
if (!sourceDirArg || !stageDirArg) {
  throw new Error("Usage: stage-theme.mjs <source-theme-dir> <stage-dir>");
}

const MAX_CONFIG_BYTES = 1024 * 1024;
const MAX_IMAGE_BYTES = 16 * 1024 * 1024;
const MAX_TOTAL_IMAGE_BYTES = 32 * 1024 * 1024;
const MAX_SOURCE_IMAGE_BYTES = 50 * 1024 * 1024;
const OPEN_FLAGS = fsConstants.O_RDONLY | (fsConstants.O_NOFOLLOW ?? 0);

function assertContained(rootPath, candidatePath, label) {
  const relative = path.relative(rootPath, candidatePath);
  if (
    relative === ""
    || (!path.isAbsolute(relative) && relative !== ".." && !relative.startsWith(`..${path.sep}`))
  ) return;
  throw new Error(`${label} must stay inside its theme directory`);
}

function sameStat(left, right) {
  return left.isFile() && right.isFile()
    && left.dev === right.dev
    && left.ino === right.ino
    && left.size === right.size
    && left.mtimeMs === right.mtimeMs
    && left.ctimeMs === right.ctimeMs;
}

async function readStableFile(filePath, label, maxBytes) {
  let handle;
  try {
    handle = await fs.open(filePath, OPEN_FLAGS);
  } catch (error) {
    if (error.code === "ELOOP") throw new Error(`${label} must not be a symbolic link`);
    throw error;
  }
  try {
    const before = await handle.stat();
    if (!before.isFile()) throw new Error(`${label} must be a regular file`);
    if (before.size > maxBytes) throw new Error(`${label} is larger than ${maxBytes} bytes`);
    const bytes = await handle.readFile();
    const after = await handle.stat();
    if (!sameStat(before, after)) {
      throw new Error(`${label} changed while it was being staged`);
    }
    if (bytes.length > maxBytes) throw new Error(`${label} is larger than ${maxBytes} bytes`);
    return { bytes, stat: after };
  } finally {
    await handle.close();
  }
}

function decodeJson(bytes, label) {
  const text = new TextDecoder("utf-8", { fatal: true }).decode(bytes);
  if (text.includes("\0")) throw new Error(`${label} contains NUL characters`);
  try {
    return JSON.parse(text);
  } catch {
    throw new Error(`${label} is not valid JSON`);
  }
}

async function writeExclusive(filePath, bytes) {
  const temporary = `${filePath}.${process.pid}.tmp`;
  try {
    await fs.writeFile(temporary, bytes, { flag: "wx", mode: 0o600 });
    await fs.rename(temporary, filePath);
  } finally {
    await fs.rm(temporary, { force: true }).catch(() => {});
  }
}

async function main() {
  const sourceRoot = await fs.realpath(sourceDirArg);
  const sourceStat = await fs.stat(sourceRoot);
  if (!sourceStat.isDirectory()) throw new Error("Theme source must be a directory");

  const configPath = path.join(sourceRoot, "theme.json");
  const config = await readStableFile(configPath, "Theme config", MAX_CONFIG_BYTES);
  const theme = validateThemeDocument(decodeJson(config.bytes, "Theme config"), "Theme config");
  const imageReferences = new Map([[theme.image, { runtime: true }]]);
  const addReference = (imageName, runtime) => {
    const previous = imageReferences.get(imageName);
    imageReferences.set(imageName, { runtime: runtime || previous?.runtime === true });
  };
  for (const role of ARTWORK_ROLES) {
    const artwork = theme.artworks?.[role];
    if (artwork === undefined) continue;
    addReference(artwork.image, true);
  }
  if (theme.schemaVersion === 2) {
    if (theme.taskBackground?.image) addReference(theme.taskBackground.image, false);
    for (const variantName of COMPOSITION_VARIANTS) {
      const variant = theme.variants[variantName];
      for (const role of COMPOSITION_ARTWORK_ROLES) {
        if (variant.artworks[role]?.image) addReference(variant.artworks[role].image, true);
      }
      for (const role of COMPOSITION_DECORATION_ROLES) {
        if (variant.decorations?.[role]?.image) addReference(variant.decorations[role].image, true);
      }
    }
    for (const layer of theme.composition.layers) {
      if (layer.type === "image") addReference(layer.asset, false);
    }
  }
  const publishedNames = new Map();
  const images = new Map();
  const runtimePublishedNames = new Set();
  for (const [imageName, reference] of imageReferences) {
    const imagePath = path.resolve(sourceRoot, imageName);
    assertContained(sourceRoot, imagePath, "Theme image");
    const maximumBytes = reference.runtime ? MAX_IMAGE_BYTES : MAX_SOURCE_IMAGE_BYTES;
    const image = await readStableFile(imagePath, `Theme image ${imageName}`, maximumBytes);
    if (image.bytes.length < 1) throw new Error("Theme image is empty");
    const digest = createHash("sha256").update(image.bytes).digest("hex");
    const extension = path.extname(imageName).toLowerCase();
    if (theme.schemaVersion === 2 && imageName.slice(4, 68) !== digest) {
      throw new Error(`Theme image content hash does not match its filename: ${imageName}`);
    }
    const publishedName = `art-${digest}${extension === ".jpeg" ? ".jpg" : extension}`;
    const existing = images.get(publishedName);
    if (existing && !existing.equals(image.bytes)) {
      throw new Error("Theme image hash collision detected");
    }
    images.set(publishedName, image.bytes);
    publishedNames.set(imageName, publishedName);
    if (reference.runtime) runtimePublishedNames.add(publishedName);
  }
  const totalImageBytes = [...runtimePublishedNames]
    .reduce((total, imageName) => total + images.get(imageName).length, 0);
  if (totalImageBytes > MAX_TOTAL_IMAGE_BYTES) {
    throw new Error("Theme images are larger than 33554432 bytes in total");
  }
  for (const [imageName, bytes] of images) {
    if (!readImageMetadata(bytes, path.extname(imageName))) {
      throw new Error(`Theme image metadata is invalid or exceeds the 16384px / 50MP safety limit: ${imageName}`);
    }
  }

  const publishedTheme = JSON.parse(JSON.stringify(theme));
  publishedTheme.image = publishedNames.get(theme.image);
  for (const role of ARTWORK_ROLES) {
    if (publishedTheme.artworks?.[role]) {
      publishedTheme.artworks[role].image = publishedNames.get(theme.artworks[role].image);
    }
  }
  if (publishedTheme.schemaVersion === 2) {
    if (publishedTheme.taskBackground !== undefined) {
      publishedTheme.taskBackground.image = publishedNames.get(theme.taskBackground.image);
    }
    for (const variantName of COMPOSITION_VARIANTS) {
      for (const role of COMPOSITION_ARTWORK_ROLES) {
        if (!publishedTheme.variants[variantName].artworks[role]) continue;
        publishedTheme.variants[variantName].artworks[role].image = publishedNames.get(
          theme.variants[variantName].artworks[role].image,
        );
      }
      for (const role of COMPOSITION_DECORATION_ROLES) {
        if (publishedTheme.variants[variantName].decorations?.[role]) {
          publishedTheme.variants[variantName].decorations[role].image = publishedNames.get(
            theme.variants[variantName].decorations[role].image,
          );
        }
      }
    }
    for (let index = 0; index < publishedTheme.composition.layers.length; index += 1) {
      if (publishedTheme.composition.layers[index].type === "image") {
        publishedTheme.composition.layers[index].asset = publishedNames.get(
          theme.composition.layers[index].asset,
        );
      }
    }
  }
  validateThemeDocument(publishedTheme, "Staged theme config");
  const publishedConfig = Buffer.from(`${JSON.stringify(publishedTheme, null, 2)}\n`, "utf8");

  const stageRoot = await fs.realpath(stageDirArg);
  const stageStat = await fs.stat(stageRoot);
  if (!stageStat.isDirectory()) throw new Error("Theme stage must be a directory");
  assertContained(stageRoot, path.join(stageRoot, "theme.json"), "Staged theme config");
  for (const imageName of images.keys()) {
    assertContained(stageRoot, path.join(stageRoot, imageName), "Staged theme image");
  }

  // Write both files from the already-open, stable descriptors. The caller
  // publishes the image first and theme.json last, so the watcher only ever
  // observes a complete pair; subsequent source edits cannot race the copy.
  for (const [imageName, bytes] of images) {
    await writeExclusive(path.join(stageRoot, imageName), bytes);
  }
  await writeExclusive(path.join(stageRoot, "theme.json"), publishedConfig);
  process.stdout.write(publishedTheme.image);
}

await main();
