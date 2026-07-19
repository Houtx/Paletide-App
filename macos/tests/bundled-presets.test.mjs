import assert from "node:assert/strict";
import crypto from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { readImageMetadata } from "../scripts/image-metadata.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const macosRoot = path.resolve(here, "..");
const presetsRoot = path.join(macosRoot, "presets");
const generatedRoot = path.join(macosRoot, "references", "generated");
const roleSpecs = {
  homeHero: { width: 2400, height: 600 },
  homeBackground: { width: 1920, height: 1200 },
  taskBackground: { width: 1920, height: 1200 },
};

function isInside(base, candidate) {
  const relative = path.relative(base, candidate);
  return Boolean(relative) && relative !== ".." &&
    !relative.startsWith(`..${path.sep}`) && !path.isAbsolute(relative);
}

async function safeRegularFile(base, relativePath, label) {
  assert.equal(typeof relativePath, "string", `${label} must be a string.`);
  assert.equal(relativePath, relativePath.trim(), `${label} must not have surrounding whitespace.`);
  assert.ok(relativePath, `${label} must not be empty.`);
  assert.ok(!relativePath.includes("\\"), `${label} must use portable POSIX separators.`);
  assert.ok(!path.posix.isAbsolute(relativePath), `${label} must be relative.`);
  assert.ok(!path.win32.isAbsolute(relativePath), `${label} must not be a Windows absolute path.`);
  assert.equal(path.posix.normalize(relativePath), relativePath, `${label} must be normalized.`);

  const realBase = await fs.realpath(base);
  const absolute = path.resolve(base, ...relativePath.split("/"));
  assert.ok(isInside(path.resolve(base), absolute), `${label} escapes its owning directory.`);
  const stat = await fs.lstat(absolute);
  assert.ok(stat.isFile() && !stat.isSymbolicLink(), `${label} must be a regular file.`);
  const realFile = await fs.realpath(absolute);
  assert.ok(isInside(realBase, realFile), `${label} resolves outside its owning directory.`);
  return absolute;
}

function sha256(bytes) {
  return crypto.createHash("sha256").update(bytes).digest("hex");
}

const presetEntries = (await fs.readdir(presetsRoot, { withFileTypes: true }))
  .filter((entry) => entry.name.startsWith("preset-"))
  .sort((left, right) => left.name.localeCompare(right.name));
assert.equal(presetEntries.length, 6, "The release must contain exactly six bundled presets.");

const presetIds = new Set();
const artworkPaths = new Set();
for (const entry of presetEntries) {
  assert.match(entry.name, /^preset-[a-z0-9-]+$/, `Invalid bundled preset directory: ${entry.name}`);
  assert.ok(entry.isDirectory() && !entry.isSymbolicLink(), `${entry.name} must be a real directory.`);

  const presetDir = path.join(presetsRoot, entry.name);
  const theme = JSON.parse(await fs.readFile(path.join(presetDir, "theme.json"), "utf8"));
  assert.equal(theme.schemaVersion, 1, `${entry.name} uses an unsupported schema.`);
  assert.equal(theme.id, entry.name, `${entry.name} must match its theme id.`);
  assert.ok(theme.artworks && typeof theme.artworks === "object" && !Array.isArray(theme.artworks),
    `${entry.name} must define layered artworks.`);
  assert.equal(theme.image, theme.artworks.homeBackground?.image,
    `${entry.name} root image must remain compatible with homeBackground.`);

  const themeArtworkPaths = new Set();
  for (const [role, expected] of Object.entries(roleSpecs)) {
    const imagePath = theme.artworks[role]?.image;
    const absolute = await safeRegularFile(presetDir, imagePath, `${entry.name}.${role}.image`);
    const relative = path.posix.join("presets", entry.name, imagePath);
    assert.ok(!themeArtworkPaths.has(relative), `${entry.name} must use a distinct file for ${role}.`);
    assert.ok(!artworkPaths.has(relative), `Bundled artwork path is reused: ${relative}`);

    const bytes = await fs.readFile(absolute);
    const metadata = readImageMetadata(bytes, path.extname(imagePath));
    assert.ok(metadata, `${relative} must be a supported, structurally valid image.`);
    assert.deepEqual(
      { width: metadata.width, height: metadata.height },
      expected,
      `${relative} has the wrong dimensions.`,
    );
    themeArtworkPaths.add(relative);
    artworkPaths.add(relative);
  }
  assert.equal(themeArtworkPaths.size, 3, `${entry.name} must reference three artwork files.`);
  presetIds.add(theme.id);
}
assert.equal(presetIds.size, 6, "Bundled preset ids must be unique.");
assert.equal(artworkPaths.size, 18, "The six presets must contribute exactly 18 artwork files.");

const manifest = JSON.parse(await fs.readFile(path.join(macosRoot, "ASSET_MANIFEST.json"), "utf8"));
assert.equal(manifest.schemaVersion, 1, "Unsupported asset manifest schema.");
assert.match(manifest.reviewedAt, /^\d{4}-\d{2}-\d{2}$/, "Asset manifest needs a review date.");
assert.ok(Array.isArray(manifest.assets), "Asset manifest must contain an asset list.");

const presetManifestRecords = manifest.assets.filter((asset) =>
  typeof asset?.path === "string" && asset.path.startsWith("presets/"));
assert.equal(presetManifestRecords.length, 18,
  "ASSET_MANIFEST.json must contain exactly the 18 bundled preset artworks.");
const manifestByPath = new Map();
for (const asset of presetManifestRecords) {
  assert.ok(!manifestByPath.has(asset.path), `Duplicate asset manifest record: ${asset.path}`);
  assert.ok(artworkPaths.has(asset.path), `Unexpected preset artwork in asset manifest: ${asset.path}`);
  assert.match(asset.sha256, /^[a-f0-9]{64}$/, `Invalid asset hash: ${asset.path}`);
  assert.equal(asset.sourceType, "ai-derived", `${asset.path} must be recorded as an AI derivative.`);
  assert.equal(asset.referenceImagesUsed, false, `${asset.path} must record that no reference image was used.`);
  assert.equal(asset.similarityReview, "passed", `${asset.path} must have a completed similarity review.`);
  assert.ok(typeof asset.rightsEvidence === "string" && asset.rightsEvidence.trim(),
    `${asset.path} must link to rights evidence.`);

  const absolute = await safeRegularFile(macosRoot, asset.path, `manifest asset ${asset.path}`);
  assert.equal(sha256(await fs.readFile(absolute)), asset.sha256, `Asset hash drifted: ${asset.path}`);
  manifestByPath.set(asset.path, asset);
}
assert.deepEqual([...manifestByPath.keys()].sort(), [...artworkPaths].sort(),
  "Every referenced preset artwork must have one current manifest record.");

const generationEntries = (await fs.readdir(generatedRoot, { withFileTypes: true }))
  .filter((entry) => entry.isDirectory())
  .sort((left, right) => left.name.localeCompare(right.name));
const generationByPreset = new Map();
for (const entry of generationEntries) {
  const recordPath = path.join(generatedRoot, entry.name, "generation.json");
  let record;
  try {
    record = JSON.parse(await fs.readFile(recordPath, "utf8"));
  } catch (error) {
    if (error?.code === "ENOENT") continue;
    throw error;
  }

  assert.equal(record.schemaVersion, 1, `${entry.name}/generation.json uses an unsupported schema.`);
  assert.match(record.generatedAt, /^\d{4}-\d{2}-\d{2}$/, `${entry.name} needs a generation date.`);
  assert.ok(record.generatedAt <= manifest.reviewedAt,
    `${entry.name} was generated after the asset manifest was reviewed.`);
  assert.equal(record.referenceImagesUsed, false, `${entry.name} must record reference-image use.`);
  assert.equal(record.similarityReview, "passed", `${entry.name} must have a similarity review.`);
  assert.ok(typeof record.tool === "string" && record.tool.trim(), `${entry.name} must record its generation tool.`);

  const target = /->\s*(preset-[a-z0-9-]+)\s*$/.exec(record.derivation)?.[1];
  assert.ok(target && presetIds.has(target), `${entry.name} must identify its bundled preset target.`);
  assert.ok(!generationByPreset.has(target), `Multiple generation records target ${target}.`);
  const source = await safeRegularFile(
    path.join(generatedRoot, entry.name),
    record.source?.path,
    `${entry.name}.source.path`,
  );
  assert.match(record.source?.sha256, /^[a-f0-9]{64}$/, `${entry.name} has an invalid source hash.`);
  assert.equal(sha256(await fs.readFile(source)), record.source.sha256,
    `Generated source hash drifted: ${entry.name}/${record.source.path}`);
  generationByPreset.set(target, recordPath);
}
assert.equal(generationByPreset.size, 6, "Each bundled preset must have exactly one generation record.");
assert.deepEqual([...generationByPreset.keys()].sort(), [...presetIds].sort(),
  "Generation records must cover all six bundled presets.");

console.log("PASS: six bundled presets have safe three-role artwork, dimensions, hashes, and generation records.");
