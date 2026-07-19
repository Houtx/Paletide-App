import assert from "node:assert/strict";
import { generateKeyPairSync, sign } from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import {
  PRODUCTION_PUBLIC_KEY_SHA256,
  installedLicensePaths,
  publicKeyFingerprint,
  validateInstalledLicense,
} from "../scripts/license-check.mjs";
import { canonicalFlatPayload, deriveInstallationID } from "../scripts/license-lease.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, "..");
const temporary = await fs.mkdtemp(path.join("/tmp", "paletide-license-check-"));

try {
  const productionKey = await fs.readFile(path.join(root, "assets", "license-public-key.pem"));
  assert.equal(publicKeyFingerprint(productionKey), PRODUCTION_PUBLIC_KEY_SHA256);

  const home = path.join(temporary, "home");
  const projectRoot = path.join(temporary, "engine");
  const paths = installedLicensePaths({ home, projectRoot });
  assert.equal(
    paths.envelopePath,
    path.join(home, "Library", "Application Support", "Paletide", "license-lease.json"),
  );
  await fs.mkdir(path.dirname(paths.envelopePath), { recursive: true });
  await fs.mkdir(path.dirname(paths.publicKeyPath), { recursive: true });

  const { privateKey, publicKey } = generateKeyPairSync("ed25519");
  const publicKeyPem = publicKey.export({ type: "spki", format: "pem" });
  const expectedHash = publicKeyFingerprint(publicKeyPem);
  const fallbackID = "5f67a943-1af8-4bc5-a51d-1047130f76ee";
  await fs.writeFile(paths.publicKeyPath, publicKeyPem, { mode: 0o600 });
  await fs.writeFile(paths.fallbackInstallationIDPath, `${fallbackID}\n`, { mode: 0o600 });

  const issuedAt = "2026-07-19T03:00:00Z";
  const payload = {
    schema_version: 1,
    product_id: "paletide",
    installation_id: fallbackID,
    nonce: "runtime-wrapper-test",
    status: "active",
    message: "授权有效",
    customer: "test",
    license_expires_at: "",
    issued_at: issuedAt,
    valid_until: "2026-07-19T03:15:00Z",
  };
  const envelope = {
    payload,
    signature: sign(null, canonicalFlatPayload(payload), privateKey).toString("base64"),
  };
  await fs.writeFile(paths.envelopePath, JSON.stringify(envelope), { mode: 0o600 });

  const result = await validateInstalledLicense({
    home,
    projectRoot,
    platformUUID: null,
    now: new Date("2026-07-19T03:30:00Z"),
    expectedPublicKeyHash: expectedHash,
  });
  assert.equal(result.valid, true);
  assert.equal(result.installationID, fallbackID);

  const issuedAtMilliseconds = Date.parse(issuedAt);
  const lateOffline = await validateInstalledLicense({
    home,
    projectRoot,
    platformUUID: null,
    now: new Date(issuedAtMilliseconds + 47 * 60 * 60 * 1000),
    expectedPublicKeyHash: expectedHash,
  });
  assert.equal(lateOffline.valid, true);
  await assert.rejects(
    validateInstalledLicense({
      home,
      projectRoot,
      platformUUID: null,
      now: new Date(issuedAtMilliseconds + 48 * 60 * 60 * 1000 + 1),
      expectedPublicKeyHash: expectedHash,
    }),
    (error) => error?.code === "lease_expired",
  );
  await assert.rejects(
    validateInstalledLicense({
      home,
      projectRoot,
      platformUUID: null,
      now: new Date("2026-07-19T03:30:00Z"),
    }),
    (error) => error?.code === "invalid_public_key",
  );

  const vector = deriveInstallationID("00112233-4455-6677-8899-AABBCCDDEEFF");
  assert.equal(vector, "750a0def-6ce8-54aa-be2a-45d14b0b17d2");
  console.log("PASS: installed runtime checks the production key fingerprint and private lease paths.");
} finally {
  await fs.rm(temporary, { recursive: true, force: true });
}
