import fs from "node:fs/promises";
import { constants as fsConstants } from "node:fs";
import { createHash, randomUUID } from "node:crypto";
import { spawn } from "node:child_process";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { inspectImageContent, sniffImageFormat } from "./image-metadata.mjs";
import {
  ARTWORK_ROLES,
  COMPOSITION_ARTWORK_ROLES,
  COMPOSITION_DECORATION_ROLES,
  COMPOSITION_VARIANTS,
  validateThemeDocument,
  validateThemeEditorRequest,
} from "./theme-schema.mjs";

const scriptPath = fileURLToPath(import.meta.url);
const here = path.dirname(scriptPath);
const injectorPath = path.join(here, "injector.mjs");
const MAX_REQUEST_BYTES = 1024 * 1024;
const MAX_SOURCE_BYTES = 50 * 1024 * 1024;
const MAX_IMAGE_BYTES = 16 * 1024 * 1024;
const MAX_TOTAL_IMAGE_BYTES = 32 * 1024 * 1024;
const MAX_STORED_ASSET_BYTES = 50 * 1024 * 1024;
const MAX_LOCK_OWNER_BYTES = 4096;
const LOCK_INITIALIZATION_GRACE_MS = 2000;
const OPEN_FLAGS = fsConstants.O_RDONLY | (fsConstants.O_NOFOLLOW ?? 0);
const SOURCE_EXTENSIONS = new Set([
  ".png", ".jpg", ".jpeg", ".webp", ".heic", ".heif", ".tif", ".tiff",
]);
const CONVERTED_SOURCE_EXTENSIONS = new Set([".heic", ".heif", ".tif", ".tiff"]);

function parseArgs(argv) {
  const options = { optionsJSON: "", stateRoot: "", noApply: false };
  for (let index = 0; index < argv.length; index += 1) {
    const argument = argv[index];
    if (argument === "--options-json") options.optionsJSON = argv[++index] ?? "";
    else if (argument === "--state-root") options.stateRoot = argv[++index] ?? "";
    else if (argument === "--no-apply") options.noApply = true;
    else throw new Error(`Unknown argument: ${argument}`);
  }
  if (!path.isAbsolute(options.optionsJSON)) throw new Error("--options-json must be an absolute path.");
  if (!path.isAbsolute(options.stateRoot)) throw new Error("--state-root must be an absolute path.");
  return options;
}

function assertContained(rootPath, candidatePath, label) {
  const relative = path.relative(rootPath, candidatePath);
  if (
    relative === ""
    || (!path.isAbsolute(relative) && relative !== ".." && !relative.startsWith(`..${path.sep}`))
  ) return;
  throw new Error(`${label} must stay inside ${rootPath}.`);
}

function sameStat(left, right) {
  return left.isFile() && right.isFile()
    && left.dev === right.dev
    && left.ino === right.ino
    && left.size === right.size
    && left.mtimeMs === right.mtimeMs
    && left.ctimeMs === right.ctimeMs;
}

async function readStableFile(filePath, label, maximumBytes) {
  let handle;
  try {
    handle = await fs.open(filePath, OPEN_FLAGS);
  } catch (error) {
    if (error.code === "ELOOP") throw new Error(`${label} must not be a symbolic link.`);
    throw error;
  }
  try {
    const before = await handle.stat();
    if (!before.isFile()) throw new Error(`${label} must be a regular file.`);
    if (before.size < 1 || before.size > maximumBytes) {
      throw new Error(`${label} must be non-empty and no larger than ${maximumBytes} bytes.`);
    }
    const bytes = await handle.readFile();
    const after = await handle.stat();
    if (!sameStat(before, after)) throw new Error(`${label} changed while it was being read.`);
    if (bytes.length < 1 || bytes.length > maximumBytes) {
      throw new Error(`${label} must be non-empty and no larger than ${maximumBytes} bytes.`);
    }
    return bytes;
  } finally {
    await handle.close();
  }
}

function decodeJSON(bytes, label) {
  let text;
  try {
    text = new TextDecoder("utf-8", { fatal: true }).decode(bytes);
  } catch {
    throw new Error(`${label} must be strict UTF-8.`);
  }
  if (text.includes("\0")) throw new Error(`${label} contains NUL characters.`);
  try {
    return JSON.parse(text);
  } catch {
    throw new Error(`${label} is not valid JSON.`);
  }
}

function run(command, args, label) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, { stdio: ["ignore", "pipe", "pipe"] });
    let stdout = "";
    let stderr = "";
    child.stdout.on("data", (chunk) => { stdout += chunk; });
    child.stderr.on("data", (chunk) => { stderr += chunk; });
    child.once("error", reject);
    child.once("close", (code) => {
      if (code === 0) resolve(stdout);
      else reject(new Error(`${label} failed: ${stderr.trim() || `exit ${code}`}`));
    });
  });
}

async function prepareImage(sourcePath, role, stageRoot) {
  const extension = path.extname(sourcePath).toLowerCase();
  const label = `Theme source image ${role}`;
  const sourceBytes = await readStableFile(sourcePath, label, MAX_SOURCE_BYTES);
  const sniffed = sniffImageFormat(sourceBytes);
  const inspected = inspectImageContent(sourceBytes);
  if (sniffed && !inspected && !sniffed.requiresConversion) {
    throw new Error(
      `${label} ${sniffed.format.toUpperCase()} metadata is invalid or exceeds the 16384px / 50MP safety limit.`,
    );
  }
  const convertsSource = sniffed?.requiresConversion === true
    || (!sniffed && CONVERTED_SOURCE_EXTENSIONS.has(extension));
  if (!inspected && !convertsSource) {
    if (SOURCE_EXTENSIONS.has(extension)) {
      throw new Error(`${label} does not contain a valid PNG, JPEG, or WebP image.`);
    }
    throw new Error(`Theme editor request artworks.${role}.image has an unsupported image format.`);
  }
  const stableExtension = inspected?.extension ?? sniffed?.extension ?? extension;
  const stableSource = path.join(stageRoot, `.source-${role}${stableExtension}`);
  await fs.writeFile(stableSource, sourceBytes, { flag: "wx", mode: 0o600 });
  const converted = path.join(stageRoot, `.prepared-${role}.jpg`);
  try {
    if (inspected?.format === "jpeg" && sourceBytes.length <= MAX_IMAGE_BYTES) {
      await fs.writeFile(converted, sourceBytes, { flag: "wx", mode: 0o600 });
    } else {
      await run("/usr/bin/sips", [
        "-s", "format", "jpeg", "-s", "formatOptions", "82", "-Z", "2400",
        stableSource, "--out", converted,
      ], `Image conversion for ${role}`);
    }
    const preparedBytes = await readStableFile(converted, `Prepared theme image ${role}`, MAX_IMAGE_BYTES);
    const prepared = inspectImageContent(preparedBytes);
    if (prepared?.format !== "jpeg") {
      throw new Error(`Prepared theme image ${role} is not a valid JPEG image.`);
    }
    const digest = createHash("sha256").update(preparedBytes).digest("hex");
    const imageName = `art-${digest}.jpg`;
    const destination = path.join(stageRoot, imageName);
    try {
      await fs.writeFile(destination, preparedBytes, { flag: "wx", mode: 0o600 });
    } catch (error) {
      if (error.code !== "EEXIST") throw error;
      const existing = await readStableFile(destination, `Prepared theme image ${role}`, MAX_IMAGE_BYTES);
      if (!existing.equals(preparedBytes)) throw new Error("Theme image hash collision detected.");
    }
    return { imageName, size: preparedBytes.length };
  } finally {
    await fs.rm(stableSource, { force: true }).catch(() => {});
    await fs.rm(converted, { force: true }).catch(() => {});
  }
}

async function writeHashedAsset(bytes, extension, stageRoot, label, maximumBytes) {
  const digest = createHash("sha256").update(bytes).digest("hex");
  const normalizedExtension = extension === ".jpeg" ? ".jpg" : extension;
  const imageName = `art-${digest}${normalizedExtension}`;
  const destination = path.join(stageRoot, imageName);
  try {
    await fs.writeFile(destination, bytes, { flag: "wx", mode: 0o600 });
  } catch (error) {
    if (error.code !== "EEXIST") throw error;
    const existing = await readStableFile(destination, label, maximumBytes);
    if (!existing.equals(bytes)) throw new Error(`Theme asset hash collision detected: ${imageName}`);
  }
  return { imageName, size: bytes.length, digest };
}

async function prepareCompositionAsset(sourcePath, label, stageRoot, { runtime }) {
  const extension = path.extname(sourcePath).toLowerCase();
  const sourceBytes = await readStableFile(sourcePath, label, MAX_SOURCE_BYTES);
  const sniffed = sniffImageFormat(sourceBytes);
  const inspected = inspectImageContent(sourceBytes);
  if (sniffed && !inspected && !sniffed.requiresConversion) {
    throw new Error(
      `${label} ${sniffed.format.toUpperCase()} metadata is invalid or exceeds the 16384px / 50MP safety limit.`,
    );
  }
  if (inspected) {
    const maximumBytes = runtime ? MAX_IMAGE_BYTES : MAX_STORED_ASSET_BYTES;
    if (sourceBytes.length > maximumBytes) {
      throw new Error(`${label} must be no larger than ${maximumBytes} bytes.`);
    }
    return writeHashedAsset(sourceBytes, inspected.extension, stageRoot, label, maximumBytes);
  }
  const convertsSource = sniffed?.requiresConversion === true
    || (!sniffed && CONVERTED_SOURCE_EXTENSIONS.has(extension));
  if (!convertsSource) {
    if (SOURCE_EXTENSIONS.has(extension)) {
      throw new Error(
        `${label} does not contain a valid PNG, JPEG, or WebP image, or exceeds the 16384px / 50MP safety limit.`,
      );
    }
    throw new Error(`${label} has an unsupported image format.`);
  }

  const token = randomUUID();
  const stableSource = path.join(stageRoot, `.source-${token}${sniffed?.extension ?? extension}`);
  const converted = path.join(stageRoot, `.prepared-${token}.png`);
  await fs.writeFile(stableSource, sourceBytes, { flag: "wx", mode: 0o600 });
  try {
    await run("/usr/bin/sips", ["-s", "format", "png", stableSource, "--out", converted], label);
    const maximumBytes = runtime ? MAX_IMAGE_BYTES : MAX_STORED_ASSET_BYTES;
    const preparedBytes = await readStableFile(converted, `Prepared ${label}`, maximumBytes);
    const prepared = inspectImageContent(preparedBytes);
    if (prepared?.format !== "png") {
      throw new Error(`Prepared ${label} metadata is invalid or exceeds the 16384px / 50MP safety limit.`);
    }
    return writeHashedAsset(
      preparedBytes,
      prepared.extension,
      stageRoot,
      `Prepared ${label}`,
      maximumBytes,
    );
  } finally {
    await fs.rm(stableSource, { force: true }).catch(() => {});
    await fs.rm(converted, { force: true }).catch(() => {});
  }
}

async function existingLibraryTheme(themesRoot, libraryID) {
  const directory = path.join(themesRoot, libraryID);
  assertContained(themesRoot, directory, "Theme library directory");
  const canonical = await fs.realpath(directory).catch((error) => {
    if (error.code === "ENOENT") throw new Error(`Theme not found: ${libraryID}`);
    throw error;
  });
  assertContained(themesRoot, canonical, "Theme library directory");
  const stat = await fs.lstat(canonical);
  if (!stat.isDirectory() || stat.isSymbolicLink()) throw new Error("Theme library entry must be a directory.");
  const configBytes = await readStableFile(path.join(canonical, "theme.json"), "Theme library config", MAX_REQUEST_BYTES);
  const config = validateThemeDocument(decodeJSON(configBytes, "Theme library config"), "Theme library config");
  if (config.id !== libraryID) throw new Error("Theme library directory id does not match theme.json.");
  return { config, directory: canonical };
}

async function nextCustomID(themesRoot) {
  for (let attempt = 0; attempt < 10; attempt += 1) {
    const timestamp = Date.now().toString(36);
    const suffix = randomUUID().replaceAll("-", "").slice(0, 12);
    const id = `custom-${timestamp}-${suffix}`;
    try {
      await fs.lstat(path.join(themesRoot, id));
    } catch (error) {
      if (error.code === "ENOENT") return id;
      throw error;
    }
  }
  throw new Error("Could not allocate a unique custom theme id.");
}

function buildTheme(request, id, prepared, baseTheme = null) {
  const artworks = {};
  for (const role of ARTWORK_ROLES) {
    const source = request.artworks[role];
    const artworkEffects = request.effectsMode === "inherit"
      ? baseTheme?.artworks?.[role]?.effects
      : request.effectsMode === "custom" ? source.effects : undefined;
    artworks[role] = {
      image: prepared[role].imageName,
      ...(source.focusX === undefined ? {} : { focusX: source.focusX }),
      ...(source.focusY === undefined ? {} : { focusY: source.focusY }),
      ...(source.zoom === undefined ? {} : { zoom: source.zoom }),
      ...(artworkEffects === undefined ? {} : { effects: artworkEffects }),
    };
  }
  return {
    schemaVersion: 1,
    id,
    name: request.name,
    brandSubtitle: baseTheme?.brandSubtitle ?? "PALETIDE",
    tagline: baseTheme?.tagline ?? "Make something wonderful.",
    projectPrefix: baseTheme?.projectPrefix ?? "选择项目 · ",
    projectLabel: baseTheme?.projectLabel ?? "◉  选择项目",
    statusText: baseTheme?.statusText ?? "PALETIDE ACTIVE",
    quote: baseTheme?.quote ?? "MAKE SOMETHING WONDERFUL",
    image: artworks.homeBackground.image,
    appearance: request.appearance,
    art: {
      safeArea: request.safeArea,
      taskMode: request.taskMode,
    },
    artworks,
    ...(request.colorsMode === "inherit" && baseTheme?.colors !== undefined
      ? { colors: baseTheme.colors }
      : request.colorsMode === "inherit" && request.colors !== undefined
        ? { colors: request.colors }
      : request.colorsMode === "custom" ? { colors: request.colors } : {}),
    ...(request.effectsMode === "inherit" && baseTheme?.effects !== undefined
      ? { effects: baseTheme.effects }
      : request.effectsMode === "custom" ? { effects: request.effects } : {}),
  };
}

function preparedArtwork(source, imageName) {
  return {
    image: imageName,
    ...(source.focusX === undefined ? {} : { focusX: source.focusX }),
    ...(source.focusY === undefined ? {} : { focusY: source.focusY }),
    ...(source.zoom === undefined ? {} : { zoom: source.zoom }),
    ...(source.effects === undefined ? {} : { effects: source.effects }),
  };
}

function metadataValue(request, baseTheme, key, fallback) {
  return request[key] ?? baseTheme?.[key] ?? fallback;
}

async function prepareV2Theme(request, id, stageRoot, baseTheme = null) {
  const runtimeImages = new Map();
  const prepareRuntime = async (sourcePath, label) => {
    const prepared = await prepareCompositionAsset(sourcePath, label, stageRoot, { runtime: true });
    runtimeImages.set(prepared.imageName, prepared.size);
    return prepared.imageName;
  };

  const artworks = {};
  for (const role of ARTWORK_ROLES) {
    const source = request.artworks[role];
    const imageName = await prepareRuntime(source.image, `Theme output artworks.${role}`, stageRoot);
    artworks[role] = preparedArtwork(source, imageName);
  }

  const variants = {};
  for (const variantName of COMPOSITION_VARIANTS) {
    const sourceVariant = request.variants[variantName];
    const variant = { artworks: {} };
    for (const role of COMPOSITION_ARTWORK_ROLES) {
      const source = sourceVariant.artworks[role];
      if (source === undefined) continue;
      const imageName = await prepareRuntime(
        source.image,
        `Theme output variants.${variantName}.artworks.${role}`,
      );
      variant.artworks[role] = preparedArtwork(source, imageName);
    }
    if (sourceVariant.decorations !== undefined) {
      variant.decorations = {};
      for (const role of COMPOSITION_DECORATION_ROLES) {
        const source = sourceVariant.decorations[role];
        if (source === undefined) continue;
        const imageName = await prepareRuntime(
          source.image,
          `Theme output variants.${variantName}.decorations.${role}`,
        );
        variant.decorations[role] = {
          image: imageName,
          ...(source.opacity === undefined ? {} : { opacity: source.opacity }),
          ...(source.motion === undefined ? {} : { motion: source.motion }),
        };
      }
    }
    variants[variantName] = variant;
  }
  // The wide variant is the compatibility profile consumed by v1-aware UI.
  artworks.homeHero = variants.wide.artworks.homeHero;
  artworks.homeBackground = variants.wide.artworks.homeBackground;

  const totalRuntimeBytes = [...runtimeImages.values()].reduce((sum, size) => sum + size, 0);
  if (totalRuntimeBytes > MAX_TOTAL_IMAGE_BYTES) {
    throw new Error("Prepared runtime theme images must be no larger than 32 MB in total.");
  }

  const composition = JSON.parse(JSON.stringify(request.composition));
  for (let index = 0; index < composition.layers.length; index += 1) {
    const layer = composition.layers[index];
    if (layer.type !== "image") continue;
    const prepared = await prepareCompositionAsset(
      layer.asset,
      `Theme source composition.layers[${index}].asset`,
      stageRoot,
      { runtime: false },
    );
    layer.asset = prepared.imageName;
  }

  const preparedTaskBackground = await prepareCompositionAsset(
    request.taskBackground.image,
    "Theme source taskBackground.image",
    stageRoot,
    { runtime: false },
  );
  const taskBackground = preparedArtwork(request.taskBackground, preparedTaskBackground.imageName);

  return {
    schemaVersion: 2,
    kind: "composition",
    id,
    name: request.name,
    brandSubtitle: metadataValue(request, baseTheme, "brandSubtitle", "PALETIDE"),
    tagline: metadataValue(request, baseTheme, "tagline", "Make something wonderful."),
    projectPrefix: metadataValue(request, baseTheme, "projectPrefix", "选择项目 · "),
    projectLabel: metadataValue(request, baseTheme, "projectLabel", "◉  选择项目"),
    statusText: metadataValue(request, baseTheme, "statusText", "PALETIDE ACTIVE"),
    quote: metadataValue(request, baseTheme, "quote", "MAKE SOMETHING WONDERFUL"),
    image: artworks.homeBackground.image,
    appearance: request.appearance,
    ...(request.art === undefined ? {} : { art: request.art }),
    artworks,
    ...(request.colors === undefined ? {} : { colors: request.colors }),
    ...(request.effects === undefined ? {} : { effects: request.effects }),
    variants,
    components: request.components,
    composition,
    taskBackground,
  };
}

async function validateStagedTheme(stageRoot) {
  await run(
    process.execPath,
    [injectorPath, "--check-payload", "--theme-dir", stageRoot],
    "Staged theme validation",
  );
}

async function installNewTheme(stageRoot, targetDirectory) {
  try {
    await fs.lstat(targetDirectory);
    throw new Error(`Theme id already exists: ${path.basename(targetDirectory)}`);
  } catch (error) {
    if (error.code !== "ENOENT") throw error;
  }
  await fs.rename(stageRoot, targetDirectory);
}

function referencedThemeAssets(theme) {
  const referenced = new Set([theme.image]);
  for (const role of ARTWORK_ROLES) {
    if (theme.artworks?.[role]?.image) referenced.add(theme.artworks[role].image);
  }
  if (theme.schemaVersion === 2) {
    if (theme.taskBackground?.image) referenced.add(theme.taskBackground.image);
    for (const variantName of COMPOSITION_VARIANTS) {
      const variant = theme.variants[variantName];
      for (const role of COMPOSITION_ARTWORK_ROLES) {
        if (variant.artworks[role]?.image) referenced.add(variant.artworks[role].image);
      }
      for (const role of COMPOSITION_DECORATION_ROLES) {
        if (variant.decorations?.[role]?.image) referenced.add(variant.decorations[role].image);
      }
    }
    for (const layer of theme.composition.layers) {
      if (layer.type === "image") referenced.add(layer.asset);
    }
  }
  return referenced;
}

async function updateTheme(stageRoot, targetDirectory, committedTheme) {
  const addedAssets = [];
  let committed = false;
  try {
    const entries = await fs.readdir(stageRoot, { withFileTypes: true });
    for (const entry of entries) {
      if (!entry.isFile() || entry.name === "theme.json") continue;
      const source = path.join(stageRoot, entry.name);
      const destination = path.join(targetDirectory, entry.name);
      try {
        const existing = await fs.lstat(destination);
        if (!existing.isFile() || existing.isSymbolicLink()) {
          throw new Error(`Theme asset destination is not a regular file: ${entry.name}`);
        }
        const [left, right] = await Promise.all([
          readStableFile(source, `Staged theme asset ${entry.name}`, MAX_STORED_ASSET_BYTES),
          readStableFile(destination, `Existing theme asset ${entry.name}`, MAX_STORED_ASSET_BYTES),
        ]);
        if (!left.equals(right)) throw new Error(`Theme asset hash collision detected: ${entry.name}`);
      } catch (error) {
        if (error.code !== "ENOENT") throw error;
        await fs.rename(source, destination);
        addedAssets.push(destination);
      }
    }
    // theme.json is the commit marker. Until this atomic rename succeeds the
    // previous document references only the previous complete asset set.
    await fs.rename(path.join(stageRoot, "theme.json"), path.join(targetDirectory, "theme.json"));
    committed = true;
  } catch (error) {
    if (!committed) {
      await Promise.all(addedAssets.map((asset) => fs.rm(asset, { force: true }).catch(() => {})));
    }
    throw error;
  }

  // Orphan cleanup is maintenance after a successful commit. It must never
  // turn a complete saved theme into a reported transaction failure.
  const referenced = referencedThemeAssets(committedTheme);
  const entries = await fs.readdir(targetDirectory, { withFileTypes: true }).catch(() => []);
  for (const entry of entries) {
    if (entry.name === "theme.json" || referenced.has(entry.name)) continue;
    if (![".png", ".jpg", ".jpeg", ".webp"].includes(path.extname(entry.name).toLowerCase())) continue;
    const candidate = path.join(targetDirectory, entry.name);
    const stat = await fs.lstat(candidate).catch(() => null);
    if (stat?.isFile() && !stat.isSymbolicLink()) await fs.rm(candidate).catch(() => {});
  }
}

function validLockOwner(value) {
  return value && typeof value === "object" && !Array.isArray(value)
    && Number.isInteger(value.pid) && value.pid > 0
    && typeof value.token === "string" && /^[A-Za-z0-9-]{16,80}$/.test(value.token)
    && typeof value.createdAt === "number" && Number.isFinite(value.createdAt) && value.createdAt > 0;
}

function processIsAlive(pid) {
  try {
    process.kill(pid, 0);
    return true;
  } catch (error) {
    if (error.code === "EPERM") return true;
    if (error.code === "ESRCH") return false;
    throw error;
  }
}

async function inspectLock(lockPath) {
  const stat = await fs.lstat(lockPath);
  if (!stat.isDirectory() || stat.isSymbolicLink()) {
    throw new Error("Theme transaction lock path is not a regular directory.");
  }
  let owner = null;
  try {
    const bytes = await readStableFile(
      path.join(lockPath, "owner.json"),
      "Theme transaction lock owner",
      MAX_LOCK_OWNER_BYTES,
    );
    const decoded = decodeJSON(bytes, "Theme transaction lock owner");
    if (validLockOwner(decoded)) owner = decoded;
  } catch (error) {
    if (error.code !== "ENOENT") owner = null;
  }
  return { owner, stat };
}

async function restoreQuarantinedLock(quarantinePath, lockPath) {
  try {
    await fs.rename(quarantinePath, lockPath);
  } catch (error) {
    if (error.code !== "EEXIST" && error.code !== "ENOTEMPTY") throw error;
  }
}

async function quarantineStaleLock(stateRoot, lockPath, snapshot) {
  const quarantinePath = path.join(
    stateRoot,
    `.theme-transaction.stale-${randomUUID()}`,
  );
  try {
    await fs.rename(lockPath, quarantinePath);
  } catch (error) {
    if (error.code === "ENOENT") return false;
    throw error;
  }
  const moved = await inspectLock(quarantinePath).catch(() => null);
  const sameDirectory = moved
    && moved.stat.dev === snapshot.stat.dev
    && moved.stat.ino === snapshot.stat.ino;
  const sameOwner = !snapshot.owner || moved?.owner?.token === snapshot.owner.token;
  if (!sameDirectory || !sameOwner) {
    await restoreQuarantinedLock(quarantinePath, lockPath);
    throw new Error("Theme transaction lock changed while stale recovery was in progress.");
  }
  await fs.rm(quarantinePath, { recursive: true, force: true });
  return true;
}

async function releaseOwnedLock(lockPath, stateRoot, token) {
  const current = await inspectLock(lockPath).catch(() => null);
  if (current?.owner?.token !== token) return;
  const releasePath = path.join(
    stateRoot,
    `.theme-transaction.release-${randomUUID()}`,
  );
  try {
    await fs.rename(lockPath, releasePath);
  } catch (error) {
    if (error.code === "ENOENT") return;
    throw error;
  }
  const moved = await inspectLock(releasePath).catch(() => null);
  if (moved?.owner?.token !== token) {
    await restoreQuarantinedLock(releasePath, lockPath);
    return;
  }
  await fs.rm(releasePath, { recursive: true, force: true });
}

export async function acquireTransactionLock(stateRoot) {
  const lockPath = path.join(stateRoot, ".theme-transaction.lock");
  for (let attempt = 0; attempt < 5; attempt += 1) {
    const token = randomUUID();
    try {
      await fs.mkdir(lockPath, { mode: 0o700 });
    } catch (error) {
      if (error.code !== "EEXIST") throw error;
      const snapshot = await inspectLock(lockPath);
      const initializing = !snapshot.owner
        && Date.now() - snapshot.stat.mtimeMs < LOCK_INITIALIZATION_GRACE_MS;
      if (initializing || (snapshot.owner && processIsAlive(snapshot.owner.pid))) {
        throw new Error("Another theme save is in progress. Try again in a moment.");
      }
      if (await quarantineStaleLock(stateRoot, lockPath, snapshot)) continue;
      continue;
    }
    const owner = { pid: process.pid, token, createdAt: Date.now() };
    const temporaryOwner = path.join(lockPath, `.owner-${token}.tmp`);
    try {
      await fs.writeFile(
        temporaryOwner,
        `${JSON.stringify(owner)}\n`,
        { flag: "wx", mode: 0o600 },
      );
      await fs.rename(temporaryOwner, path.join(lockPath, "owner.json"));
    } catch (error) {
      await fs.rm(lockPath, { recursive: true, force: true }).catch(() => {});
      throw error;
    }
    return async () => {
      await releaseOwnedLock(lockPath, stateRoot, token);
    };
  }
  throw new Error("Could not acquire the theme transaction lock after stale recovery.");
}

async function main() {
  const options = parseArgs(process.argv.slice(2));
  const requestBytes = await readStableFile(options.optionsJSON, "Theme editor request", MAX_REQUEST_BYTES);
  const request = validateThemeEditorRequest(
    decodeJSON(requestBytes, "Theme editor request"),
    "Theme editor request",
  );
  if (options.noApply) request.apply = false;

  const stateRoot = await fs.realpath(options.stateRoot);
  const stateStat = await fs.lstat(stateRoot);
  if (!stateStat.isDirectory() || stateStat.isSymbolicLink()) {
    throw new Error("Theme state root must be a regular directory.");
  }
  const releaseLock = await acquireTransactionLock(stateRoot);
  try {
    const themesRoot = path.join(stateRoot, "themes");
    await fs.mkdir(themesRoot, { recursive: true, mode: 0o700 });
    const canonicalThemesRoot = await fs.realpath(themesRoot);
    assertContained(stateRoot, canonicalThemesRoot, "Theme library root");

    let existing = null;
    if (request.operation !== "create") {
      existing = await existingLibraryTheme(canonicalThemesRoot, request.libraryID);
    }
    if (
      request.operation === "update"
      && existing.config.schemaVersion !== request.schemaVersion
    ) {
      throw new Error(
        "A theme update must preserve its schema version. Create a designer copy instead.",
      );
    }
    const id = request.operation === "update"
      ? request.libraryID
      : await nextCustomID(canonicalThemesRoot);
    const targetDirectory = path.join(canonicalThemesRoot, id);
    assertContained(canonicalThemesRoot, targetDirectory, "Theme destination");

    const stageRoot = await fs.mkdtemp(path.join(stateRoot, ".theme-save-"));
    let stageOwned = true;
    try {
      await fs.chmod(stageRoot, 0o700);
      let theme;
      if (request.schemaVersion === 1) {
        const prepared = {};
        for (const role of ARTWORK_ROLES) {
          prepared[role] = await prepareImage(request.artworks[role].image, role, stageRoot);
        }
        const uniqueImages = new Map();
        for (const item of Object.values(prepared)) uniqueImages.set(item.imageName, item.size);
        const totalBytes = [...uniqueImages.values()].reduce((sum, size) => sum + size, 0);
        if (totalBytes > MAX_TOTAL_IMAGE_BYTES) {
          throw new Error("Prepared theme images must be no larger than 32 MB in total.");
        }
        theme = buildTheme(request, id, prepared, existing?.config ?? null);
      } else {
        theme = await prepareV2Theme(request, id, stageRoot, existing?.config ?? null);
      }
      validateThemeDocument(theme, "Generated theme config");
      await fs.writeFile(
        path.join(stageRoot, "theme.json"),
        `${JSON.stringify(theme, null, 2)}\n`,
        { flag: "wx", mode: 0o600 },
      );
      await validateStagedTheme(stageRoot);

      if (request.operation === "update") {
        await updateTheme(stageRoot, existing.directory, theme);
      } else {
        await installNewTheme(stageRoot, targetDirectory);
        stageOwned = false;
      }
      process.stdout.write(`${JSON.stringify({ id, name: request.name, apply: request.apply })}\n`);
    } finally {
      if (stageOwned) await fs.rm(stageRoot, { recursive: true, force: true }).catch(() => {});
    }
  } finally {
    await releaseLock();
  }
}

if (path.resolve(process.argv[1] || "") === path.resolve(scriptPath)) await main();
