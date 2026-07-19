import assert from "node:assert/strict";
import { generateKeyPairSync, sign } from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";
import {
  CLOCK_ROLLBACK_TOLERANCE_SECONDS,
  MAX_ENVELOPE_BYTES,
  OFFLINE_GRACE_SECONDS,
  canonicalFlatPayload,
  deriveInstallationID,
  resolveInstallationID,
  validateLicenseLease,
} from "../scripts/license-lease.mjs";

const tempRoot = await fs.mkdtemp(path.join("/tmp", "paletide-license-lease-"));
const platformUUID = "00112233-4455-6677-8899-AABBCCDDEEFF";
const installationID = deriveInstallationID(platformUUID);
const { privateKey, publicKey } = generateKeyPairSync("ed25519");
const publicKeyPem = publicKey.export({ type: "spki", format: "pem" });
const issuedAt = "2026-07-19T00:30:00Z";
const validUntil = "2026-07-19T00:45:00+00:00";
const issuedAtMilliseconds = Date.parse(issuedAt);
const offlineGraceMilliseconds = 48 * 60 * 60 * 1000;

const basePayload = {
  schema_version: 1,
  product_id: "paletide",
  installation_id: installationID,
  nonce: "test-license-nonce",
  status: "active",
  message: "授权有效",
  customer: "test-customer",
  license_expires_at: "",
  issued_at: issuedAt,
  valid_until: validUntil,
};

function signedEnvelope(payload = basePayload, key = privateKey) {
  return {
    payload,
    signature: sign(null, canonicalFlatPayload(payload), key).toString("base64"),
  };
}

function encodedEnvelope(payload = basePayload, key = privateKey) {
  return Buffer.from(JSON.stringify(signedEnvelope(payload, key)), "utf8");
}

async function expectCode(promise, code) {
  await assert.rejects(promise, (error) => error?.code === code);
}

try {
  assert.equal(
    canonicalFlatPayload({ z: null, a: "授权有效", enabled: true, schema_version: 1 }).toString("utf8"),
    "{\"a\":\"授权有效\",\"enabled\":true,\"schema_version\":1,\"z\":null}",
  );
  assert.equal(OFFLINE_GRACE_SECONDS, 48 * 60 * 60);
  assert.equal(CLOCK_ROLLBACK_TOLERANCE_SECONDS, 300);

  // This fixed vector is shared with Swift: lowercase the platform UUID, hash
  // the domain plus UUID with SHA-256, then set RFC 4122 v5/variant bits.
  assert.equal(installationID, "750a0def-6ce8-54aa-be2a-45d14b0b17d2");
  assert.equal(deriveInstallationID(platformUUID.toLowerCase()), installationID);
  const fallbackPath = path.join(tempRoot, "installation-id");
  await fs.writeFile(fallbackPath, "5F67A943-1AF8-4BC5-A51D-1047130F76EE\n");
  assert.equal(
    await resolveInstallationID({ fallbackInstallationIDPath: fallbackPath }),
    "5f67a943-1af8-4bc5-a51d-1047130f76ee",
  );
  assert.equal(
    await resolveInstallationID({
      platformUUID,
      fallbackInstallationIDPath: fallbackPath,
    }),
    "5f67a943-1af8-4bc5-a51d-1047130f76ee",
  );
  await fs.writeFile(fallbackPath, "not-a-uuid\n");
  assert.equal(
    await resolveInstallationID({ platformUUID, fallbackInstallationIDPath: fallbackPath }),
    installationID,
  );
  await fs.writeFile(fallbackPath, "x".repeat(129));
  assert.equal(
    await resolveInstallationID({ platformUUID, fallbackInstallationIDPath: fallbackPath }),
    installationID,
  );

  const valid = await validateLicenseLease({
    envelopeBytes: encodedEnvelope(),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds + 30 * 60 * 1000,
  });
  assert.deepEqual(valid, {
    valid: true,
    status: "active",
    productID: "paletide",
    installationID,
    issuedAt: issuedAtMilliseconds,
    validUntil: Date.parse(validUntil),
    offlineDeadline: issuedAtMilliseconds + offlineGraceMilliseconds,
    licenseExpiresAt: null,
  });
  const unicodeCustomer = await validateLicenseLease({
    envelopeBytes: encodedEnvelope({ ...basePayload, customer: "客".repeat(200) }),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds,
  });
  assert.equal(unicodeCustomer.valid, true);
  await expectCode(validateLicenseLease({
    envelopeBytes: encodedEnvelope({ ...basePayload, customer: "客".repeat(201) }),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds,
  }), "invalid_payload");

  const exactDeadline = await validateLicenseLease({
    envelopeBytes: encodedEnvelope(),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds + offlineGraceMilliseconds,
  });
  assert.equal(exactDeadline.valid, true);
  await expectCode(validateLicenseLease({
    envelopeBytes: encodedEnvelope(),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds + offlineGraceMilliseconds + 1,
  }), "lease_expired");

  const tampered = signedEnvelope();
  tampered.payload.message = "tampered";
  await expectCode(validateLicenseLease({
    envelopeBytes: Buffer.from(JSON.stringify(tampered)),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds,
  }), "invalid_signature");

  await expectCode(validateLicenseLease({
    envelopeBytes: encodedEnvelope({ ...basePayload, installation_id: "00000000-0000-4000-8000-000000000000" }),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds,
  }), "installation_mismatch");
  await expectCode(validateLicenseLease({
    envelopeBytes: encodedEnvelope({ ...basePayload, product_id: "lazyfish-assistant" }),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds,
  }), "product_mismatch");
  for (const status of ["revoked", "expired", "device_limit", "invalid", "future-status"]) {
    await expectCode(validateLicenseLease({
      envelopeBytes: encodedEnvelope({ ...basePayload, status }),
      publicKeyPem,
      platformUUID,
      now: issuedAtMilliseconds,
    }), "status_not_active");
  }
  await expectCode(validateLicenseLease({
    envelopeBytes: encodedEnvelope({ ...basePayload, unexpected: "field" }),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds,
  }), "invalid_payload");
  await expectCode(validateLicenseLease({
    envelopeBytes: encodedEnvelope({
      ...basePayload,
      license_expires_at: "2026-07-19T00:29:59Z",
    }),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds,
  }), "license_expired");

  const rollbackBoundary = await validateLicenseLease({
    envelopeBytes: encodedEnvelope(),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds - 5 * 60 * 1000,
  });
  assert.equal(rollbackBoundary.valid, true);
  await expectCode(validateLicenseLease({
    envelopeBytes: encodedEnvelope(),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds - 5 * 60 * 1000 - 1,
  }), "clock_rollback");

  await expectCode(validateLicenseLease({
    envelopeBytes: encodedEnvelope({ ...basePayload, valid_until: "2026-07-19T00:45:00" }),
    publicKeyPem,
    platformUUID,
    now: issuedAtMilliseconds,
  }), "invalid_timestamp");

  const envelopePath = path.join(tempRoot, "lease.json");
  const publicKeyPath = path.join(tempRoot, "license-public.pem");
  await fs.writeFile(envelopePath, encodedEnvelope());
  await fs.writeFile(publicKeyPath, publicKeyPem);
  assert.equal((await validateLicenseLease({
    envelopePath,
    publicKeyPath,
    platformUUID,
    now: issuedAtMilliseconds,
  })).valid, true);
  await fs.writeFile(envelopePath, Buffer.alloc(MAX_ENVELOPE_BYTES + 1, 0x20));
  await expectCode(validateLicenseLease({
    envelopePath,
    publicKeyPath,
    platformUUID,
    now: issuedAtMilliseconds,
  }), "envelope_too_large");

  console.log("PASS: signed license leases are device-bound, size-bounded, and expire after 48 hours.");
} finally {
  await fs.rm(tempRoot, { recursive: true, force: true });
}
