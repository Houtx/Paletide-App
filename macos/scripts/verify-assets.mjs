import crypto from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";

const root = path.resolve(process.argv[2] || new URL("..", import.meta.url).pathname);
const manifestPath = path.join(root, "ASSET_MANIFEST.json");
const manifest = JSON.parse(await fs.readFile(manifestPath, "utf8"));

if (manifest.schemaVersion !== 1 || !Array.isArray(manifest.assets) || !manifest.assets.length) {
  throw new Error("ASSET_MANIFEST.json is missing a supported non-empty asset list.");
}

const allowedExtensions = new Set([".png", ".jpg", ".jpeg", ".webp", ".heic", ".tif", ".tiff"]);
const discovered = new Set(["app/AppIcon-1024.png"]);

async function collect(relativeDirectory) {
  const entries = await fs.readdir(path.join(root, relativeDirectory), { withFileTypes: true });
  for (const entry of entries) {
    const relative = path.posix.join(relativeDirectory, entry.name);
    if (entry.isDirectory()) await collect(relative);
    else if (entry.isFile() && allowedExtensions.has(path.extname(entry.name).toLowerCase())) discovered.add(relative);
  }
}

for (const directory of ["assets", "presets"]) await collect(directory);

const listed = new Set();
for (const asset of manifest.assets) {
  if (!asset || typeof asset.path !== "string" || !asset.path || path.isAbsolute(asset.path)) {
    throw new Error("Every asset path must be a non-empty relative path.");
  }
  const normalized = path.posix.normalize(asset.path);
  if (normalized !== asset.path || normalized.startsWith("../") || listed.has(normalized)) {
    throw new Error(`Unsafe or duplicate asset path: ${asset.path}`);
  }
  if (asset.commercialUse !== true || asset.containsPeople !== false || asset.containsThirdPartyMarks !== false) {
    throw new Error(`Asset is not approved for bundled commercial use: ${asset.path}`);
  }
  for (const field of ["purpose", "method", "rightsEvidence", "license"]) {
    if (typeof asset[field] !== "string" || !asset[field].trim()) {
      throw new Error(`Asset ${asset.path} is missing ${field}.`);
    }
  }
  if (!["ai-generated", "ai-derived", "procedural"].includes(asset.sourceType)) {
    throw new Error(`Asset ${asset.path} has an unsupported sourceType.`);
  }
  if (asset.sourceType.startsWith("ai-")) {
    if (asset.referenceImagesUsed !== false || asset.similarityReview !== "passed") {
      throw new Error(`AI asset ${asset.path} is missing its no-reference similarity review.`);
    }
  }
  if (!/^[a-f0-9]{64}$/.test(asset.sha256)) throw new Error(`Invalid SHA-256 for ${asset.path}.`);

  const absolute = path.resolve(root, asset.path);
  if (!absolute.startsWith(`${root}${path.sep}`)) throw new Error(`Asset escapes project root: ${asset.path}`);
  const stat = await fs.lstat(absolute);
  if (!stat.isFile() || stat.isSymbolicLink()) throw new Error(`Asset must be a regular file: ${asset.path}`);
  const actual = crypto.createHash("sha256").update(await fs.readFile(absolute)).digest("hex");
  if (actual !== asset.sha256) throw new Error(`Asset hash drifted: ${asset.path}`);
  listed.add(normalized);
}

const missing = [...discovered].filter((item) => !listed.has(item));
const absent = [...listed].filter((item) => !discovered.has(item));
if (missing.length || absent.length) {
  throw new Error(`Asset manifest mismatch. Unlisted: ${missing.join(", ") || "none"}; absent: ${absent.join(", ") || "none"}`);
}

console.log(`PASS: ${listed.size} bundled visual assets have current commercial-use records.`);
