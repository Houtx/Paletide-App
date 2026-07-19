import { execFile } from "node:child_process";
import { createHash, createPublicKey } from "node:crypto";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { promisify } from "node:util";
import { fileURLToPath } from "node:url";
import { LicenseLeaseError, validateLicenseLease } from "./license-lease.mjs";

const execFileAsync = promisify(execFile);
const scriptPath = fileURLToPath(import.meta.url);
const scriptRoot = path.resolve(path.dirname(scriptPath), "..");

export const PRODUCTION_PUBLIC_KEY_SHA256 =
  "bf1e5b91dafb00e7b3c351042a34aea5e71bdb3906074dd23eff586d52d8a106";

export function installedLicensePaths({ home = os.homedir(), projectRoot = scriptRoot } = {}) {
  const licenseRoot = path.join(home, "Library", "Application Support", "Paletide");
  return Object.freeze({
    licenseRoot,
    envelopePath: path.join(licenseRoot, "license-lease.json"),
    fallbackInstallationIDPath: path.join(licenseRoot, "installation-id"),
    publicKeyPath: path.join(projectRoot, "assets", "license-public-key.pem"),
  });
}

export async function readPlatformUUID() {
  try {
    const { stdout } = await execFileAsync(
      "/usr/sbin/ioreg",
      ["-rd1", "-c", "IOPlatformExpertDevice"],
      {
        encoding: "utf8",
        maxBuffer: 1024 * 1024,
        timeout: 5000,
        env: { PATH: "/usr/bin:/bin:/usr/sbin:/sbin" },
      },
    );
    const match = /"IOPlatformUUID"\s*=\s*"([0-9A-Fa-f-]{36})"/.exec(stdout);
    return match?.[1] ?? null;
  } catch {
    return null;
  }
}

export function publicKeyFingerprint(publicKeyPem) {
  let key;
  try {
    key = createPublicKey(publicKeyPem);
  } catch {
    throw new LicenseLeaseError("invalid_public_key", "license public key could not be loaded");
  }
  if (key.asymmetricKeyType !== "ed25519") {
    throw new LicenseLeaseError("invalid_public_key", "license public key must be Ed25519");
  }
  const spki = key.export({ type: "spki", format: "der" });
  return createHash("sha256").update(spki).digest("hex");
}

export async function validateInstalledLicense({
  home,
  projectRoot,
  envelopePath,
  fallbackInstallationIDPath,
  publicKeyPath,
  platformUUID,
  now,
  expectedPublicKeyHash = PRODUCTION_PUBLIC_KEY_SHA256,
} = {}) {
  const defaults = installedLicensePaths({ home, projectRoot });
  const resolvedPublicKeyPath = publicKeyPath ?? defaults.publicKeyPath;
  let publicKeyPem;
  try {
    publicKeyPem = await fs.readFile(resolvedPublicKeyPath);
  } catch {
    throw new LicenseLeaseError("invalid_public_key", "license public key is unavailable");
  }
  if (publicKeyPem.length > 16 * 1024) {
    throw new LicenseLeaseError("invalid_public_key", "license public key is too large");
  }
  if (publicKeyFingerprint(publicKeyPem) !== expectedPublicKeyHash) {
    throw new LicenseLeaseError("invalid_public_key", "license public key fingerprint does not match");
  }

  const resolvedPlatformUUID = platformUUID === undefined
    ? await readPlatformUUID()
    : platformUUID;
  return validateLicenseLease({
    envelopePath: envelopePath ?? defaults.envelopePath,
    publicKeyPem,
    platformUUID: resolvedPlatformUUID,
    fallbackInstallationIDPath:
      fallbackInstallationIDPath ?? defaults.fallbackInstallationIDPath,
    now: now ?? new Date(),
  });
}

if (path.resolve(process.argv[1] ?? "") === path.resolve(scriptPath)) {
  try {
    const result = await validateInstalledLicense();
    process.stdout.write(`${JSON.stringify({
      valid: true,
      status: result.status,
      offlineDeadline: new Date(result.offlineDeadline).toISOString(),
    })}\n`);
  } catch (error) {
    const code = error instanceof LicenseLeaseError ? error.code : "license_check_failed";
    console.error(`[paletide] license check failed (${code})`);
    process.exitCode = 2;
  }
}
