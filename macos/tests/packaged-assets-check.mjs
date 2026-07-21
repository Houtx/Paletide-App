import assert from "node:assert/strict";
import crypto from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";
import { readImageMetadata } from "../scripts/image-metadata.mjs";

const engineRoot = path.resolve(process.argv[2] || "");
const auditRoot = process.argv[3] ? path.resolve(process.argv[3]) : null;
const roles = {
  homeHero: { width: 2400, height: 600 },
  homeBackground: { width: 1920, height: 1200 },
  taskBackground: { width: 1920, height: 1200 },
};

assert.ok(process.argv[2], "Usage: packaged-assets-check.mjs <engine-root> [audit-root]");

async function regularFile(root, relative, label) {
  const absolute = path.resolve(root, ...relative.split("/"));
  const rootPrefix = `${path.resolve(root)}${path.sep}`;
  assert.ok(absolute.startsWith(rootPrefix), `${label} escapes its package root.`);
  const stat = await fs.lstat(absolute);
  assert.ok(stat.isFile() && !stat.isSymbolicLink(), `${label} must be a regular file.`);
  return absolute;
}

async function assertAbsent(target, label) {
  try {
    await fs.lstat(target);
    assert.fail(`${label} must not be included in the customer package.`);
  } catch (error) {
    if (error?.code !== "ENOENT") throw error;
  }
}

function sha256(bytes) {
  return crypto.createHash("sha256").update(bytes).digest("hex");
}

const manifestPath = await regularFile(engineRoot, "ASSET_MANIFEST.json", "engine manifest");
await regularFile(engineRoot, "ASSET_LICENSES.md", "engine asset license");
await regularFile(engineRoot, "assets/license-public-key.pem", "license public key");
const licenseCheckPath = await regularFile(engineRoot, "scripts/license-check.mjs", "license runtime check");
await regularFile(engineRoot, "scripts/license-lease.mjs", "signed lease verifier");
await regularFile(engineRoot, "scripts/theme-schema.mjs", "theme schema validator");
await regularFile(engineRoot, "scripts/theme-transaction.mjs", "theme transaction runtime");
const commonPath = await regularFile(engineRoot, "scripts/common-macos.sh", "macOS runtime helpers");
await assertAbsent(path.join(engineRoot, "tests"), "development tests");
await assertAbsent(path.join(engineRoot, "scripts", "license-test-node"), "test license wrapper");
const commonText = await fs.readFile(commonPath, "utf8");
assert.ok(
  commonText.includes('"$RUNTIME_NODE" "$LICENSE_CHECKER"'),
  "Packaged license gate must use the signature-verified Codex runtime.",
);
assert.ok(!commonText.includes("PALETIDE_TEST_"), "Test-only license flags leaked into runtime helpers.");
assert.ok(
  !(await fs.readFile(licenseCheckPath, "utf8")).includes("PALETIDE_TEST_"),
  "Test-only license flags leaked into the packaged checker.",
);
await regularFile(
  engineRoot,
  "references/asset-provenance.md",
  "engine asset provenance",
);
await assertAbsent(
  path.join(engineRoot, "references", "generated"),
  "generated master artwork",
);

const manifestText = await fs.readFile(manifestPath, "utf8");
const manifest = JSON.parse(manifestText);
const manifestByPath = new Map(manifest.assets.map((asset) => [asset.path, asset]));
for (const asset of manifest.assets) {
  const evidencePath = String(asset.rightsEvidence || "").split("#", 1)[0];
  assert.ok(evidencePath, `Missing rights evidence for ${asset.path}.`);
  await regularFile(engineRoot, evidencePath, `rights evidence for ${asset.path}`);
}

const presetsRoot = path.join(engineRoot, "presets");
const presetEntries = (await fs.readdir(presetsRoot, { withFileTypes: true }))
  .filter((entry) => entry.name.startsWith("preset-"))
  .sort((left, right) => left.name.localeCompare(right.name));
assert.equal(presetEntries.length, 6, "The packaged app must contain exactly six presets.");

const artworkPaths = new Set();
for (const entry of presetEntries) {
  assert.ok(entry.isDirectory() && !entry.isSymbolicLink(), `${entry.name} must be a directory.`);
  const presetRoot = path.join(presetsRoot, entry.name);
  const themePath = await regularFile(presetRoot, "theme.json", `${entry.name} theme`);
  const theme = JSON.parse(await fs.readFile(themePath, "utf8"));
  assert.equal(theme.id, entry.name, `${entry.name} must match its packaged theme id.`);
  assert.equal(
    theme.image,
    theme.artworks?.homeBackground?.image,
    `${entry.name} must retain its single-image fallback.`,
  );

  const presetArtworkPaths = new Set();
  for (const [role, expected] of Object.entries(roles)) {
    const image = theme.artworks?.[role]?.image;
    assert.equal(typeof image, "string", `${entry.name}.${role} must name an image.`);
    const imagePath = await regularFile(presetRoot, image, `${entry.name}.${role}`);
    const relative = path.posix.join("presets", entry.name, image);
    assert.ok(!presetArtworkPaths.has(relative), `${entry.name} must use three distinct images.`);
    assert.ok(!artworkPaths.has(relative), `Packaged artwork path is reused: ${relative}`);

    const bytes = await fs.readFile(imagePath);
    const metadata = readImageMetadata(bytes, path.extname(image));
    assert.ok(metadata, `${relative} is not a valid packaged image.`);
    assert.deepEqual(
      { width: metadata.width, height: metadata.height },
      expected,
      `${relative} has unexpected packaged dimensions.`,
    );
    const record = manifestByPath.get(relative);
    assert.ok(record, `${relative} is missing from the packaged manifest.`);
    assert.equal(sha256(bytes), record.sha256, `${relative} does not match its packaged manifest hash.`);
    presetArtworkPaths.add(relative);
    artworkPaths.add(relative);
  }
  assert.equal(presetArtworkPaths.size, 3, `${entry.name} must contain three referenced images.`);
}
assert.equal(artworkPaths.size, 18, "The packaged app must contain exactly 18 referenced preset images.");
assert.equal(
  manifest.assets.filter((asset) => asset.path.startsWith("presets/")).length,
  18,
  "The packaged manifest must contain exactly 18 preset records.",
);

if (auditRoot) {
  const auditManifestPath = await regularFile(auditRoot, "ASSET_MANIFEST.json", "DMG audit manifest");
  await regularFile(auditRoot, "ASSET_LICENSES.md", "DMG asset license");
  await regularFile(
    auditRoot,
    "references/asset-provenance.md",
    "DMG asset provenance",
  );
  await assertAbsent(
    path.join(auditRoot, "references", "generated"),
    "generated master artwork in DMG audit records",
  );
  assert.equal(
    await fs.readFile(auditManifestPath, "utf8"),
    manifestText,
    "The DMG audit manifest must match the manifest embedded in the app.",
  );
  for (const asset of manifest.assets) {
    const evidencePath = String(asset.rightsEvidence || "").split("#", 1)[0];
    await regularFile(auditRoot, evidencePath, `DMG rights evidence for ${asset.path}`);
  }
}

console.log("PASS: packaged app contains six presets, 18 reviewed images, and self-contained audit records.");
