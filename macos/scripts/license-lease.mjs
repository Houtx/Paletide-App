import { createHash, createPublicKey, verify as verifySignature } from "node:crypto";
import fs from "node:fs/promises";
import { TextDecoder } from "node:util";

export const MAX_ENVELOPE_BYTES = 64 * 1024;
export const OFFLINE_GRACE_SECONDS = 48 * 60 * 60;
export const CLOCK_ROLLBACK_TOLERANCE_SECONDS = 5 * 60;
export const INSTALLATION_ID_DOMAIN = "com.feiaway.paletide.installation-id.v1\0";

const MAX_PUBLIC_KEY_BYTES = 16 * 1024;
const MAX_INSTALLATION_ID_BYTES = 128;
const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const TIMESTAMP_PATTERN = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.(\d{1,9}))?(Z|([+-])(\d{2}):(\d{2}))$/;
const PAYLOAD_KEYS = new Set([
  "schema_version", "product_id", "installation_id", "nonce", "status", "message",
  "customer", "license_expires_at", "issued_at", "valid_until",
]);
const utf8Decoder = new TextDecoder("utf-8", { fatal: true });

export class LicenseLeaseError extends Error {
  constructor(code, message) {
    super(message);
    this.name = "LicenseLeaseError";
    this.code = code;
  }
}

function fail(code, message) {
  throw new LicenseLeaseError(code, message);
}

function isPlainObject(value) {
  if (value === null || typeof value !== "object" || Array.isArray(value)) return false;
  const prototype = Object.getPrototypeOf(value);
  return prototype === Object.prototype || prototype === null;
}

function assertWellFormedUnicode(value, label) {
  for (let index = 0; index < value.length; index += 1) {
    const unit = value.charCodeAt(index);
    if (unit >= 0xd800 && unit <= 0xdbff) {
      const next = value.charCodeAt(index + 1);
      if (!(next >= 0xdc00 && next <= 0xdfff)) {
        fail("invalid_payload", `${label} contains an unpaired Unicode surrogate`);
      }
      index += 1;
    } else if (unit >= 0xdc00 && unit <= 0xdfff) {
      fail("invalid_payload", `${label} contains an unpaired Unicode surrogate`);
    }
  }
}

function compareUnicodeCodePoints(left, right) {
  const leftPoints = Array.from(left, (character) => character.codePointAt(0));
  const rightPoints = Array.from(right, (character) => character.codePointAt(0));
  const length = Math.min(leftPoints.length, rightPoints.length);
  for (let index = 0; index < length; index += 1) {
    if (leftPoints[index] !== rightPoints[index]) return leftPoints[index] - rightPoints[index];
  }
  return leftPoints.length - rightPoints.length;
}

function canonicalScalar(value, label) {
  if (value === null || typeof value === "boolean") return JSON.stringify(value);
  if (typeof value === "string") {
    assertWellFormedUnicode(value, label);
    return JSON.stringify(value);
  }
  // The v1 server payload contains only integer numbers. Restricting numbers to
  // safe integers avoids JavaScript/Python float formatting differences.
  if (typeof value === "number" && Number.isSafeInteger(value)) return String(value);
  fail("invalid_payload", `${label} must be a flat JSON scalar`);
}

export function canonicalFlatPayload(payload) {
  if (!isPlainObject(payload)) fail("invalid_payload", "license payload must be a JSON object");
  const keys = Object.keys(payload).sort(compareUnicodeCodePoints);
  const fields = keys.map((key) => {
    assertWellFormedUnicode(key, "payload key");
    return `${JSON.stringify(key)}:${canonicalScalar(payload[key], `payload.${key}`)}`;
  });
  return Buffer.from(`{${fields.join(",")}}`, "utf8");
}

function normalizeUUID(value, label) {
  const normalized = String(value ?? "").trim().toLowerCase();
  if (!UUID_PATTERN.test(normalized)) fail("invalid_installation_id", `${label} must be a UUID`);
  return normalized;
}

function formatUUID(bytes) {
  const hex = Buffer.from(bytes).toString("hex");
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20, 32)}`;
}

export function deriveInstallationID(platformUUID) {
  const normalized = normalizeUUID(platformUUID, "platform UUID");
  const digest = createHash("sha256")
    .update(INSTALLATION_ID_DOMAIN, "utf8")
    .update(normalized, "utf8")
    .digest();
  const identifier = Buffer.from(digest.subarray(0, 16));
  // Use RFC 4122 version-5 and variant bits so Swift and Node emit the same
  // conventional UUID string even though SHA-256 supplies the source bytes.
  identifier[6] = (identifier[6] & 0x0f) | 0x50;
  identifier[8] = (identifier[8] & 0x3f) | 0x80;
  return formatUUID(identifier);
}

async function readBoundedFile(filePath, maximumBytes, tooLargeCode) {
  if (!filePath) fail("missing_file", "required license file path is missing");
  let handle;
  try {
    handle = await fs.open(filePath, "r");
    const stat = await handle.stat();
    if (!stat.isFile()) fail("invalid_file", `license path is not a regular file: ${filePath}`);
    if (stat.size > maximumBytes) fail(tooLargeCode, `license file exceeds ${maximumBytes} bytes`);

    const bytes = Buffer.alloc(maximumBytes + 1);
    let total = 0;
    while (total <= maximumBytes) {
      const requested = Math.min(8192, maximumBytes + 1 - total);
      if (requested === 0) break;
      const { bytesRead } = await handle.read(bytes, total, requested, total);
      if (bytesRead === 0) break;
      total += bytesRead;
    }
    if (total > maximumBytes) fail(tooLargeCode, `license file exceeds ${maximumBytes} bytes`);
    return bytes.subarray(0, total);
  } catch (error) {
    if (error instanceof LicenseLeaseError) throw error;
    fail("file_unavailable", `could not read license file: ${error.message}`);
  } finally {
    await handle?.close().catch(() => {});
  }
}

export async function resolveInstallationID({ platformUUID, fallbackInstallationIDPath } = {}) {
  const hasPlatformUUID = platformUUID !== undefined && platformUUID !== null
    && String(platformUUID).trim() !== "";
  if (fallbackInstallationIDPath) {
    try {
      const stat = await fs.lstat(fallbackInstallationIDPath);
      if (!stat.isFile() || stat.isSymbolicLink()) {
        fail("invalid_installation_id", "saved installation ID must be a regular file");
      }
      const bytes = await readBoundedFile(
        fallbackInstallationIDPath,
        MAX_INSTALLATION_ID_BYTES,
        "invalid_installation_id",
      );
      let value;
      try {
        value = utf8Decoder.decode(bytes);
      } catch {
        fail("invalid_installation_id", "saved installation ID is not valid UTF-8");
      }
      return normalizeUUID(value, "saved installation ID");
    } catch (error) {
      if (error?.code === "ENOENT") {
        // No fallback was ever needed; use the hardware-derived identifier.
      } else if (hasPlatformUUID) {
        return deriveInstallationID(platformUUID);
      } else {
        throw error;
      }
    }
  }
  if (hasPlatformUUID) {
    return deriveInstallationID(platformUUID);
  }
  fail("invalid_installation_id", "no stable installation ID is available");
}

function daysInMonth(year, month) {
  if (month === 2) {
    const leap = year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
    return leap ? 29 : 28;
  }
  return [4, 6, 9, 11].includes(month) ? 30 : 31;
}

export function parseTimezoneTimestamp(value, label = "timestamp") {
  if (typeof value !== "string") fail("invalid_timestamp", `${label} must be a string`);
  const match = TIMESTAMP_PATTERN.exec(value);
  if (!match) fail("invalid_timestamp", `${label} must include an ISO 8601 timezone`);

  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const hour = Number(match[4]);
  const minute = Number(match[5]);
  const second = Number(match[6]);
  const fraction = match[7] ?? "";
  const offsetHour = match[10] === undefined ? 0 : Number(match[10]);
  const offsetMinute = match[11] === undefined ? 0 : Number(match[11]);
  if (month < 1 || month > 12 || day < 1 || day > daysInMonth(year, month)
    || hour > 23 || minute > 59 || second > 59 || offsetHour > 23 || offsetMinute > 59) {
    fail("invalid_timestamp", `${label} is outside the ISO 8601 calendar range`);
  }

  const milliseconds = Number((fraction + "000").slice(0, 3));
  const base = new Date(0);
  base.setUTCFullYear(year, month - 1, day);
  base.setUTCHours(hour, minute, second, milliseconds);
  let timestamp = base.getTime();
  if (match[8] !== "Z") {
    const offset = (offsetHour * 60 + offsetMinute) * 60 * 1000;
    timestamp += match[9] === "+" ? -offset : offset;
  }
  if (!Number.isFinite(timestamp)) fail("invalid_timestamp", `${label} is invalid`);
  return timestamp;
}

function strictBase64(value) {
  if (typeof value !== "string" || value.length === 0 || value.length % 4 !== 0
    || !/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(value)) {
    fail("invalid_envelope", "license signature is not valid base64");
  }
  const decoded = Buffer.from(value, "base64");
  if (decoded.toString("base64") !== value) fail("invalid_envelope", "license signature is not canonical base64");
  return decoded;
}

function loadEd25519PublicKey(publicKeyPem) {
  let key;
  try {
    key = createPublicKey(publicKeyPem);
  } catch (error) {
    fail("invalid_public_key", `could not load license public key: ${error.message}`);
  }
  if (key.asymmetricKeyType !== "ed25519") {
    fail("invalid_public_key", "license public key must be Ed25519");
  }
  return key;
}

export function verifySignedEnvelope(envelope, publicKeyPem) {
  if (!isPlainObject(envelope) || !isPlainObject(envelope.payload)) {
    fail("invalid_envelope", "license envelope must contain a payload object");
  }
  if (Object.keys(envelope).length !== 2 || !("payload" in envelope) || !("signature" in envelope)) {
    fail("invalid_envelope", "license envelope contains unexpected fields");
  }
  const signature = strictBase64(envelope.signature);
  const canonical = canonicalFlatPayload(envelope.payload);
  const key = loadEd25519PublicKey(publicKeyPem);
  if (!verifySignature(null, canonical, key, signature)) {
    fail("invalid_signature", "license envelope signature is invalid");
  }
  return envelope.payload;
}

function normalizeNow(now) {
  const timestamp = now instanceof Date ? now.getTime() : Number(now);
  if (!Number.isFinite(timestamp)) fail("invalid_clock", "current time is invalid");
  return timestamp;
}

function validatePayload(payload, installationID, now) {
  const keys = Object.keys(payload);
  if (keys.length !== PAYLOAD_KEYS.size || keys.some((key) => !PAYLOAD_KEYS.has(key))) {
    fail("invalid_payload", "license payload fields do not match schema v1");
  }
  if (payload.schema_version !== 1) fail("unsupported_schema", "unsupported license schema");
  for (const field of [
    "product_id", "installation_id", "nonce", "status", "message", "customer",
    "license_expires_at", "issued_at", "valid_until",
  ]) {
    if (typeof payload[field] !== "string") fail("invalid_payload", `payload.${field} must be a string`);
  }
  if (Array.from(payload.nonce).length < 10 || Array.from(payload.nonce).length > 100
    || Array.from(payload.message).length === 0
    || Array.from(payload.message).length > 1000
    || Array.from(payload.customer).length > 200) {
    fail("invalid_payload", "license payload text fields exceed schema limits");
  }
  if (payload.product_id !== "paletide") fail("product_mismatch", "license belongs to another product");
  if (payload.status !== "active") fail("status_not_active", `license status is ${String(payload.status)}`);
  if (payload.installation_id !== installationID) {
    fail("installation_mismatch", "license lease belongs to another installation");
  }
  const issuedAt = parseTimezoneTimestamp(payload.issued_at, "issued_at");
  const validUntil = parseTimezoneTimestamp(payload.valid_until, "valid_until");
  if (validUntil <= issuedAt) fail("invalid_timestamp", "valid_until must be later than issued_at");
  if (validUntil - issuedAt > 24 * 60 * 60 * 1000) {
    fail("invalid_timestamp", "signed lease duration is too long");
  }

  const nowTimestamp = normalizeNow(now);
  const rollbackLimit = issuedAt - CLOCK_ROLLBACK_TOLERANCE_SECONDS * 1000;
  if (nowTimestamp < rollbackLimit) fail("clock_rollback", "system clock is earlier than the signed lease");
  const offlineDeadline = issuedAt + OFFLINE_GRACE_SECONDS * 1000;
  if (nowTimestamp > offlineDeadline) fail("lease_expired", "signed license lease has expired");
  let licenseExpiresAt = null;
  if (payload.license_expires_at !== "") {
    licenseExpiresAt = parseTimezoneTimestamp(payload.license_expires_at, "license_expires_at");
    if (nowTimestamp >= licenseExpiresAt) fail("license_expired", "license has expired");
  }

  return Object.freeze({
    valid: true,
    status: "active",
    productID: "paletide",
    installationID,
    issuedAt,
    validUntil,
    offlineDeadline,
    licenseExpiresAt,
  });
}

export async function validateLicenseLease({
  envelopePath,
  envelopeBytes,
  publicKeyPath,
  publicKeyPem,
  platformUUID,
  fallbackInstallationIDPath,
  now = new Date(),
} = {}) {
  const bytes = envelopeBytes === undefined
    ? await readBoundedFile(envelopePath, MAX_ENVELOPE_BYTES, "envelope_too_large")
    : Buffer.from(envelopeBytes);
  if (bytes.length > MAX_ENVELOPE_BYTES) {
    fail("envelope_too_large", `license envelope exceeds ${MAX_ENVELOPE_BYTES} bytes`);
  }

  let envelope;
  try {
    envelope = JSON.parse(utf8Decoder.decode(bytes));
  } catch (error) {
    fail("invalid_envelope", `license envelope is not valid UTF-8 JSON: ${error.message}`);
  }
  const keyBytes = publicKeyPem === undefined
    ? await readBoundedFile(publicKeyPath, MAX_PUBLIC_KEY_BYTES, "invalid_public_key")
    : publicKeyPem;
  const installationID = await resolveInstallationID({ platformUUID, fallbackInstallationIDPath });
  const payload = verifySignedEnvelope(envelope, keyBytes);
  return validatePayload(payload, installationID, now);
}
