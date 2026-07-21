import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { spawn } from "node:child_process";
import { acquireTransactionLock } from "../scripts/theme-transaction.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const macosRoot = path.resolve(here, "..");
const transactionScript = path.join(macosRoot, "scripts", "theme-transaction.mjs");
const fixtureImage = path.join(macosRoot, "assets", "portal-hero.png");
const alternateImage = path.join(macosRoot, "presets", "preset-forest-mist", "background.jpg");
const hasNativeImageConversion = process.platform === "darwin";
const tempRoot = await fs.mkdtemp(path.join("/tmp", "paletide-theme-transaction-"));
const stateRoot = path.join(tempRoot, "state");

function runTransaction(requestPath, extra = []) {
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [
      transactionScript,
      "--options-json", requestPath,
      "--state-root", stateRoot,
      ...extra,
    ], { stdio: ["ignore", "pipe", "pipe"] });
    let stdout = "";
    let stderr = "";
    child.stdout.on("data", (chunk) => { stdout += chunk; });
    child.stderr.on("data", (chunk) => { stderr += chunk; });
    child.once("error", reject);
    child.once("close", (code) => {
      if (code === 0) resolve(JSON.parse(stdout));
      else reject(new Error(stderr || `theme transaction exited with ${code}`));
    });
  });
}

function runTool(command, args) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, { stdio: ["ignore", "ignore", "pipe"] });
    let stderr = "";
    child.stderr.on("data", (chunk) => { stderr += chunk; });
    child.once("error", reject);
    child.once("close", (code) => {
      if (code === 0) resolve();
      else reject(new Error(stderr || `${command} exited with ${code}`));
    });
  });
}

async function writeRequest(name, request) {
  const requestPath = path.join(tempRoot, name);
  await fs.writeFile(requestPath, `${JSON.stringify(request)}\n`, { mode: 0o600 });
  return requestPath;
}

async function writeLockOwner(lockPath, owner) {
  await fs.writeFile(
    path.join(lockPath, "owner.json"),
    `${JSON.stringify(owner)}\n`,
    { mode: 0o600 },
  );
}

function jpegWithApplicationPadding(bytes, minimumBytes) {
  const chunks = [bytes.subarray(0, 2)];
  let size = bytes.length;
  while (size < minimumBytes) {
    const payloadSize = Math.min(65_533, Math.max(0, minimumBytes - size - 4));
    const segment = Buffer.alloc(payloadSize + 4);
    segment[0] = 0xff;
    segment[1] = 0xef;
    segment.writeUInt16BE(payloadSize + 2, 2);
    chunks.push(segment);
    size += segment.length;
  }
  chunks.push(bytes.subarray(2));
  return Buffer.concat(chunks);
}

function requestFor(operation, options = {}) {
  const colorsMode = options.colorsMode ?? "custom";
  const effectsMode = options.effectsMode ?? "custom";
  const artwork = {
    image: options.image ?? fixtureImage,
    focusX: 0.4,
    focusY: 0.6,
    zoom: 1.25,
    ...(effectsMode === "custom" ? {
      effects: { opacity: 0.8, brightness: 1.1, saturation: 1.2, blur: 2, scrim: 0.2 },
    } : {}),
  };
  return {
    schemaVersion: 1,
    operation,
    ...(options.libraryID ? { libraryID: options.libraryID } : {}),
    apply: options.apply ?? false,
    name: options.name ?? "主题事务",
    appearance: "dark",
    safeArea: "center",
    taskMode: "ambient",
    colorsMode,
    effectsMode,
    artworks: { homeHero: artwork, homeBackground: artwork, taskBackground: artwork },
    ...(colorsMode === "custom" ? { colors: {
      background: "#071116",
      panel: "#0b1a20",
      panelAlt: "#10272c",
      accent: "#7cff46",
      accentAlt: "#b8ff3d",
      secondary: "#36d7e8",
      highlight: "#642a8c",
      text: "#e9fff1",
      muted: "#9ebdb3",
      line: "#4b7d5c",
    } } : operation === "create" && colorsMode === "inherit" && options.preservedColors
      ? { colors: options.preservedColors } : {}),
    ...(effectsMode === "custom" ? { effects: {
      artwork: artwork.effects,
      surface: {
        material: "glass", opacity: 0.8, blur: 16, border: 0.5, cornerRadius: 12, shadow: 0.5,
      },
      glow: { mode: "soft", intensity: 0.5 },
      motion: { mode: "dynamic", intensity: 0.75 },
    } } : {}),
  };
}

function v2RequestFor(operation, options = {}) {
  const image = options.image ?? fixtureImage;
  const artwork = { image, focusX: 0.5, focusY: 0.5, zoom: 1 };
  const renderedTaskArtwork = {
    ...artwork,
    effects: { opacity: 1, brightness: 1, saturation: 1, blur: 0, scrim: 0 },
  };
  const variant = {
    artworks: {
      homeHero: artwork,
      homeBackground: artwork,
      suggestionCards: artwork,
      composer: artwork,
      sidebar: artwork,
    },
    decorations: {
      homeHeaderBadge: { image, opacity: 0.8, motion: "float" },
      composerCornerDecal: { image, motion: "pulse" },
    },
  };
  const geometry = { x: 0.1, y: 0.1, width: 0.5, height: 0.5, rotation: 0 };
  return {
    schemaVersion: 2,
    kind: "composition",
    operation,
    ...(options.libraryID ? { libraryID: options.libraryID } : {}),
    apply: options.apply ?? false,
    name: options.name ?? "设计师主题",
    appearance: "dark",
    art: { safeArea: "center", taskMode: "ambient" },
    artworks: { homeHero: artwork, homeBackground: artwork, taskBackground: renderedTaskArtwork },
    colors: { accent: "#7cff46", text: "#e9fff1" },
    effects: { surface: { material: "glass", opacity: 0.8 }, glow: { mode: "vivid", intensity: 0.7 } },
    variants: { wide: variant, compact: variant },
    taskBackground: {
      image: options.taskBackgroundSource ?? image,
      focusX: 0.25,
      focusY: 0.75,
      zoom: 1.5,
      effects: { brightness: 0.9, saturation: 1.2 },
    },
    components: {
      layout: {
        heroHeight: 380,
        contentWidth: 1080,
        outerMargin: 32,
        cardGap: 16,
        cardOverlap: 24,
      },
      homeHero: { surface: { opacity: 0.8 }, glow: { mode: "vivid", intensity: 0.7 } },
      suggestionCards: { surface: { cornerRadius: 16 }, glow: { mode: "soft", intensity: 0.4 } },
      composer: { surface: { blur: 16 }, glow: { mode: "soft" } },
      sidebar: { surface: { shadow: 0.3 }, glow: { mode: "off" } },
    },
    composition: {
      template: "portraitPoster",
      layers: [
        {
          id: "portrait",
          type: "image",
          region: "homeHero",
          asset: options.layerImage ?? image,
          background: true,
          wide: geometry,
          compact: { ...geometry, hidden: true },
          opacity: 0.9,
          blend: "screen",
          shadow: 0.5,
        },
        {
          id: "title",
          type: "text",
          region: "homeHeaderBadge",
          text: "Paletide",
          font: "serif",
          color: "#ffffff",
          fontSize: 0.12,
          alignment: "center",
          wide: geometry,
          compact: geometry,
        },
        {
          id: "frame",
          type: "shape",
          region: "composerCornerDecal",
          shape: "rectangle",
          fill: "#112233",
          stroke: "#ffffff",
          strokeWidth: 0.01,
          wide: geometry,
          compact: geometry,
        },
      ],
    },
  };
}

try {
  await fs.mkdir(stateRoot);
  const jpegBytes = await fs.readFile(alternateImage);
  const mislabeledJPEG = path.join(tempRoot, "jpeg-content.PNG");
  const mislabeledPNG = path.join(tempRoot, "png-content.JPEG");
  const mislabeledTIFF = path.join(tempRoot, "tiff-content.png");
  const mislabeledHEIC = path.join(tempRoot, "heic-content.jpg");
  await fs.writeFile(mislabeledJPEG, jpegBytes);
  await fs.copyFile(fixtureImage, mislabeledPNG);
  if (hasNativeImageConversion) {
    await runTool("/usr/bin/sips", [
      "-s", "format", "tiff", "-Z", "8", fixtureImage, "--out", mislabeledTIFF,
    ]);
    await runTool("/usr/bin/sips", [
      "-s", "format", "heic", "-Z", "8", fixtureImage, "--out", mislabeledHEIC,
    ]);
  }

  const createPath = await writeRequest(
    "create.json",
    requestFor("create", { image: mislabeledJPEG }),
  );
  const lockPath = path.join(stateRoot, ".theme-transaction.lock");
  await fs.mkdir(lockPath);
  await writeLockOwner(lockPath, {
    pid: 99_999_999,
    token: "dead-owner-token-0001",
    createdAt: Date.now() - 10_000,
  });
  const created = await runTransaction(createPath);
  assert.match(created.id, /^custom-/);
  assert.equal(created.apply, false);
  await assert.rejects(fs.stat(lockPath), { code: "ENOENT" });
  assert.equal(
    (await fs.readdir(stateRoot)).filter((name) => name.startsWith(".theme-transaction.stale-")).length,
    0,
    "dead-owner quarantine should be removed after recovery",
  );
  const createdDirectory = path.join(stateRoot, "themes", created.id);
  const createdTheme = JSON.parse(await fs.readFile(path.join(createdDirectory, "theme.json"), "utf8"));
  assert.equal(createdTheme.id, created.id);
  assert.equal(createdTheme.image, createdTheme.artworks.homeBackground.image);
  assert.equal(createdTheme.effects.motion.mode, "dynamic");
  const referenced = new Set(Object.values(createdTheme.artworks).map((artwork) => artwork.image));
  assert.equal(referenced.size, 1, "identical artwork bytes should be deduplicated");
  for (const imageName of referenced) {
    assert.match(imageName, /^art-[0-9a-f]{64}\.jpg$/);
    assert.ok((await fs.stat(path.join(createdDirectory, imageName))).size > 0);
  }

  const largeJPEG = path.join(tempRoot, "large-source.JpEg");
  await fs.writeFile(
    largeJPEG,
    jpegWithApplicationPadding(jpegBytes, 17 * 1024 * 1024),
  );
  const largeJPEGPath = await writeRequest(
    "large-jpeg-create.json",
    requestFor("create", { image: largeJPEG, name: "大 JPEG 源图" }),
  );
  const largeJPEGCreated = await runTransaction(largeJPEGPath);
  const largeJPEGDirectory = path.join(stateRoot, "themes", largeJPEGCreated.id);
  const largeJPEGTheme = JSON.parse(await fs.readFile(
    path.join(largeJPEGDirectory, "theme.json"),
    "utf8",
  ));
  const largeJPEGAsset = path.join(largeJPEGDirectory, largeJPEGTheme.image);
  assert.match(largeJPEGTheme.image, /^art-[0-9a-f]{64}\.jpg$/);
  assert.ok(
    (await fs.stat(largeJPEGAsset)).size < 16 * 1024 * 1024,
    "v1 JPEG sources within 50 MB must be re-encoded into the runtime limit",
  );

  const bundledCreatePath = await writeRequest(
    "bundled-create.json",
    requestFor("create", {
      colorsMode: "inherit",
      preservedColors: { accent: "#112233", line: "rgba(1, 2, 3, .25)" },
    }),
  );
  const bundledCreate = await runTransaction(bundledCreatePath);
  const bundledCreateTheme = JSON.parse(await fs.readFile(
    path.join(stateRoot, "themes", bundledCreate.id, "theme.json"),
    "utf8",
  ));
  assert.deepEqual(
    bundledCreateTheme.colors,
    { accent: "#112233", line: "rgba(1, 2, 3, .25)" },
    "bundled create must preserve partial colors and alpha channels",
  );

  createdTheme.brandSubtitle = "CUSTOM STUDIO";
  createdTheme.tagline = "保留原主题标语";
  createdTheme.projectPrefix = "打开 · ";
  createdTheme.projectLabel = "选择一个项目";
  createdTheme.statusText = "CUSTOM ACTIVE";
  createdTheme.quote = "KEEP THE ORIGINAL WORDS";
  createdTheme.colors = { accent: "#aabbcc", line: "rgba(12, 34, 56, .4)" };
  await fs.writeFile(
    path.join(createdDirectory, "theme.json"),
    `${JSON.stringify(createdTheme, null, 2)}\n`,
  );

  const beforeFailedUpdate = await fs.readFile(path.join(createdDirectory, "theme.json"));
  const invalidUpdate = requestFor("update", { libraryID: created.id, name: "Broken" });
  invalidUpdate.effects.surface.blur = 31;
  const invalidPath = await writeRequest("invalid-update.json", invalidUpdate);
  await assert.rejects(runTransaction(invalidPath), /surface\.blur/);
  assert.deepEqual(await fs.readFile(path.join(createdDirectory, "theme.json")), beforeFailedUpdate);

  const updatePath = await writeRequest(
    "update.json",
    requestFor("update", {
      libraryID: created.id,
      name: "更新后的主题",
      apply: true,
      colorsMode: "inherit",
      effectsMode: "inherit",
    }),
  );
  const updated = await runTransaction(updatePath, ["--no-apply"]);
  assert.equal(updated.id, created.id, "updates must preserve their custom id");
  assert.equal(updated.apply, false, "CLI no-apply must override the request");
  const updatedTheme = JSON.parse(await fs.readFile(path.join(createdDirectory, "theme.json"), "utf8"));
  assert.equal(updatedTheme.name, "更新后的主题");
  assert.equal(updatedTheme.brandSubtitle, "CUSTOM STUDIO");
  assert.equal(updatedTheme.tagline, "保留原主题标语");
  assert.equal(updatedTheme.projectPrefix, "打开 · ");
  assert.equal(updatedTheme.projectLabel, "选择一个项目");
  assert.equal(updatedTheme.statusText, "CUSTOM ACTIVE");
  assert.equal(updatedTheme.quote, "KEEP THE ORIGINAL WORDS");
  assert.deepEqual(updatedTheme.colors, { accent: "#aabbcc", line: "rgba(12, 34, 56, .4)" });
  assert.equal(updatedTheme.effects.motion.mode, "dynamic");
  assert.equal(updatedTheme.artworks.homeHero.effects.opacity, 0.8);

  await fs.mkdir(lockPath);
  await writeLockOwner(lockPath, {
    pid: process.pid,
    token: "live-owner-token-0001",
    createdAt: Date.now(),
  });
  const beforeLockContention = await fs.readFile(path.join(createdDirectory, "theme.json"));
  await assert.rejects(runTransaction(updatePath), /Another theme save is in progress/);
  assert.deepEqual(await fs.readFile(path.join(createdDirectory, "theme.json")), beforeLockContention);
  await fs.rm(lockPath, { recursive: true });

  await fs.mkdir(lockPath);
  const oldTime = new Date(Date.now() - 10_000);
  await fs.utimes(lockPath, oldTime, oldTime);
  await runTransaction(updatePath, ["--no-apply"]);
  await assert.rejects(fs.stat(lockPath), { code: "ENOENT" });

  const releaseOwned = await acquireTransactionLock(stateRoot);
  await fs.rm(lockPath, { recursive: true });
  await fs.mkdir(lockPath);
  const replacementOwner = {
    pid: process.pid,
    token: "replacement-token-0001",
    createdAt: Date.now(),
  };
  await writeLockOwner(lockPath, replacementOwner);
  await releaseOwned();
  assert.deepEqual(
    JSON.parse(await fs.readFile(path.join(lockPath, "owner.json"), "utf8")),
    replacementOwner,
    "release must not delete a lock whose owner token was replaced",
  );
  await fs.rm(lockPath, { recursive: true });

  const presetDirectory = path.join(stateRoot, "themes", "preset-source");
  await fs.mkdir(presetDirectory);
  await fs.copyFile(fixtureImage, path.join(presetDirectory, "background.png"));
  await fs.writeFile(path.join(presetDirectory, "theme.json"), `${JSON.stringify({
    schemaVersion: 1,
    id: "preset-source",
    name: "Preset source",
    brandSubtitle: "PRESET BRAND",
    tagline: "Preset tagline",
    projectPrefix: "Preset · ",
    projectLabel: "Preset project",
    statusText: "PRESET ACTIVE",
    quote: "PRESET QUOTE",
    image: "background.png",
    colors: { accent: "#112233", line: "rgba(1, 2, 3, .25)" },
    effects: requestFor("create").effects,
  })}\n`);
  const duplicatePath = await writeRequest(
    "duplicate.json",
    requestFor("duplicate", {
      libraryID: "preset-source",
      name: "副本",
      colorsMode: "inherit",
      effectsMode: "inherit",
    }),
  );
  const duplicated = await runTransaction(duplicatePath);
  assert.match(duplicated.id, /^custom-/);
  assert.notEqual(duplicated.id, created.id);
  const duplicatedTheme = JSON.parse(await fs.readFile(
    path.join(stateRoot, "themes", duplicated.id, "theme.json"),
    "utf8",
  ));
  assert.equal(duplicatedTheme.id, duplicated.id);
  assert.equal(duplicatedTheme.name, "副本");
  assert.equal(duplicatedTheme.brandSubtitle, "PRESET BRAND");
  assert.equal(duplicatedTheme.tagline, "Preset tagline");
  assert.equal(duplicatedTheme.projectPrefix, "Preset · ");
  assert.equal(duplicatedTheme.projectLabel, "Preset project");
  assert.equal(duplicatedTheme.statusText, "PRESET ACTIVE");
  assert.equal(duplicatedTheme.quote, "PRESET QUOTE");
  assert.deepEqual(duplicatedTheme.colors, { accent: "#112233", line: "rgba(1, 2, 3, .25)" });
  assert.equal(duplicatedTheme.effects.surface.material, "glass");

  const classicPath = await writeRequest(
    "classic.json",
    requestFor("update", {
      libraryID: created.id,
      name: "经典模式",
      colorsMode: "auto",
      effectsMode: "classic",
      image: alternateImage,
    }),
  );
  await runTransaction(classicPath);
  const classicTheme = JSON.parse(await fs.readFile(path.join(createdDirectory, "theme.json"), "utf8"));
  assert.equal(classicTheme.colors, undefined);
  assert.equal(classicTheme.effects, undefined);
  for (const artwork of Object.values(classicTheme.artworks)) assert.equal(artwork.effects, undefined);
  const classicReferences = new Set(Object.values(classicTheme.artworks).map((artwork) => artwork.image));
  for (const oldName of new Set(Object.values(updatedTheme.artworks).map((artwork) => artwork.image))) {
    if (!classicReferences.has(oldName)) {
      await assert.rejects(fs.stat(path.join(createdDirectory, oldName)), { code: "ENOENT" });
    }
  }
  await assert.rejects(fs.stat(lockPath), { code: "ENOENT" });

  const v2CreatePath = await writeRequest(
    "v2-create.json",
    v2RequestFor("create", { image: mislabeledPNG }),
  );
  const v2Created = await runTransaction(v2CreatePath);
  const v2Directory = path.join(stateRoot, "themes", v2Created.id);
  const v2Theme = JSON.parse(await fs.readFile(path.join(v2Directory, "theme.json"), "utf8"));
  assert.equal(v2Theme.schemaVersion, 2);
  assert.equal(v2Theme.kind, "composition");
  assert.equal(v2Theme.image, v2Theme.variants.wide.artworks.homeBackground.image);
  assert.equal(v2Theme.artworks.homeHero.image, v2Theme.variants.wide.artworks.homeHero.image);
  assert.equal(v2Theme.variants.wide.artworks.suggestionCards.image, v2Theme.image);
  assert.equal(v2Theme.variants.compact.artworks.composer.image, v2Theme.image);
  assert.equal(v2Theme.variants.compact.artworks.sidebar.image, v2Theme.image);
  assert.match(v2Theme.composition.layers[0].asset, /^art-[0-9a-f]{64}\.png$/);
  assert.equal(v2Theme.composition.layers[0].background, true);
  assert.match(v2Theme.taskBackground.image, /^art-[0-9a-f]{64}\.png$/);
  assert.equal(v2Theme.taskBackground.focusX, 0.25);
  assert.equal(v2Theme.variants.compact.decorations.homeHeaderBadge.motion, "float");
  assert.equal(v2Theme.components.layout.cardOverlap, 24);
  const v2Assets = (await fs.readdir(v2Directory)).filter((name) => name !== "theme.json");
  assert.deepEqual(v2Assets, [v2Theme.image], "identical v2 runtime and source bytes must be deduplicated");
  assert.deepEqual(
    await fs.readFile(path.join(v2Directory, v2Theme.image)),
    await fs.readFile(fixtureImage),
    "v2 PNG content with a JPEG suffix must retain its bytes under a canonical PNG name",
  );

  if (hasNativeImageConversion) {
    const convertedContentPath = await writeRequest(
      "v2-converted-content.json",
      v2RequestFor("create", {
        name: "内容识别转换",
        layerImage: mislabeledHEIC,
        taskBackgroundSource: mislabeledTIFF,
      }),
    );
    const convertedContent = await runTransaction(convertedContentPath);
    const convertedContentDirectory = path.join(stateRoot, "themes", convertedContent.id);
    const convertedContentTheme = JSON.parse(await fs.readFile(
      path.join(convertedContentDirectory, "theme.json"),
      "utf8",
    ));
    assert.match(convertedContentTheme.composition.layers[0].asset, /^art-[0-9a-f]{64}\.png$/);
    assert.match(convertedContentTheme.taskBackground.image, /^art-[0-9a-f]{64}\.png$/);
    for (const imageName of [
      convertedContentTheme.composition.layers[0].asset,
      convertedContentTheme.taskBackground.image,
    ]) {
      const bytes = await fs.readFile(path.join(convertedContentDirectory, imageName));
      assert.equal(bytes[0], 0x89, "mislabeled HEIC/TIFF sources must be converted to PNG bytes");
    }
  }

  const malformedImage = path.join(tempRoot, "broken-image.PNG");
  await fs.writeFile(malformedImage, Buffer.from("not a decodable image"));
  const malformedPath = await writeRequest(
    "v2-malformed-image.json",
    v2RequestFor("create", { image: malformedImage }),
  );
  await assert.rejects(
    runTransaction(malformedPath),
    /artworks\.homeHero.*valid PNG, JPEG, or WebP image/,
  );

  const v1BeforeSchemaMismatch = await fs.readFile(path.join(createdDirectory, "theme.json"));
  const v2OverV1Path = await writeRequest(
    "v2-over-v1-update.json",
    v2RequestFor("update", { libraryID: created.id }),
  );
  await assert.rejects(runTransaction(v2OverV1Path), /preserve its schema version/);
  assert.deepEqual(
    await fs.readFile(path.join(createdDirectory, "theme.json")),
    v1BeforeSchemaMismatch,
    "designer updates must not replace a standard theme in place",
  );

  const v2BeforeSchemaMismatch = await fs.readFile(path.join(v2Directory, "theme.json"));
  const v1OverV2Path = await writeRequest(
    "v1-over-v2-update.json",
    requestFor("update", { libraryID: v2Created.id }),
  );
  await assert.rejects(runTransaction(v1OverV2Path), /preserve its schema version/);
  assert.deepEqual(
    await fs.readFile(path.join(v2Directory, "theme.json")),
    v2BeforeSchemaMismatch,
    "standard updates must not silently downgrade a designer theme",
  );

  const v2BeforeFailedUpdate = await fs.readFile(path.join(v2Directory, "theme.json"));
  const v2InvalidUpdate = v2RequestFor("update", { libraryID: v2Created.id, name: "invalid" });
  v2InvalidUpdate.components.layout.cardGap = 25;
  const v2InvalidPath = await writeRequest("v2-invalid-update.json", v2InvalidUpdate);
  await assert.rejects(runTransaction(v2InvalidPath), /cardGap/);
  assert.deepEqual(
    await fs.readFile(path.join(v2Directory, "theme.json")),
    v2BeforeFailedUpdate,
    "v2 validation failure must preserve the complete previous theme",
  );

  const fixtureBytes = await fs.readFile(fixtureImage);
  const oversizedRuntimePaths = [];
  for (let index = 0; index < 3; index += 1) {
    const imagePath = path.join(tempRoot, `runtime-${index}.png`);
    const padding = Buffer.alloc(11 * 1024 * 1024 - fixtureBytes.length, index + 1);
    await fs.writeFile(imagePath, Buffer.concat([fixtureBytes, padding]));
    oversizedRuntimePaths.push(imagePath);
  }
  const oversizedRuntimeRequest = v2RequestFor("create");
  oversizedRuntimeRequest.artworks.homeHero = {
    ...oversizedRuntimeRequest.artworks.homeHero,
    image: oversizedRuntimePaths[0],
  };
  oversizedRuntimeRequest.artworks.homeBackground = {
    ...oversizedRuntimeRequest.artworks.homeBackground,
    image: oversizedRuntimePaths[1],
  };
  oversizedRuntimeRequest.artworks.taskBackground = {
    ...oversizedRuntimeRequest.artworks.taskBackground,
    image: oversizedRuntimePaths[2],
  };
  for (const variantName of ["wide", "compact"]) {
    oversizedRuntimeRequest.variants[variantName].artworks.homeHero = {
      ...oversizedRuntimeRequest.variants[variantName].artworks.homeHero,
      image: oversizedRuntimePaths[0],
    };
    oversizedRuntimeRequest.variants[variantName].artworks.homeBackground = {
      ...oversizedRuntimeRequest.variants[variantName].artworks.homeBackground,
      image: oversizedRuntimePaths[1],
    };
  }
  const oversizedRuntimePath = await writeRequest("v2-oversized-runtime.json", oversizedRuntimeRequest);
  await assert.rejects(runTransaction(oversizedRuntimePath), /runtime theme images.*32 MB/);

  const largeTaskSource = path.join(tempRoot, "large-task-source.png");
  await fs.writeFile(
    largeTaskSource,
    Buffer.concat([fixtureBytes, Buffer.alloc(34 * 1024 * 1024 - fixtureBytes.length, 7)]),
  );
  const largeTaskSourcePath = await writeRequest(
    "v2-large-task-source.json",
    v2RequestFor("create", { taskBackgroundSource: largeTaskSource }),
  );
  const largeTaskSourceCreated = await runTransaction(largeTaskSourcePath);
  const largeTaskSourceDirectory = path.join(stateRoot, "themes", largeTaskSourceCreated.id);
  const largeTaskSourceTheme = JSON.parse(await fs.readFile(
    path.join(largeTaskSourceDirectory, "theme.json"),
    "utf8",
  ));
  assert.notEqual(
    largeTaskSourceTheme.taskBackground.image,
    largeTaskSourceTheme.artworks.taskBackground.image,
    "the editable task source must remain distinct from the baked runtime task artwork",
  );
  assert.ok(
    (await fs.stat(path.join(largeTaskSourceDirectory, largeTaskSourceTheme.taskBackground.image))).size
      > 32 * 1024 * 1024,
    "task source assets may exceed the aggregate runtime image limit",
  );
  const replacedTaskSourceName = largeTaskSourceTheme.taskBackground.image;
  const replaceTaskSourcePath = await writeRequest(
    "v2-replace-task-source.json",
    v2RequestFor("update", { libraryID: largeTaskSourceCreated.id }),
  );
  await runTransaction(replaceTaskSourcePath);
  const replacedTaskSourceTheme = JSON.parse(await fs.readFile(
    path.join(largeTaskSourceDirectory, "theme.json"),
    "utf8",
  ));
  assert.notEqual(replacedTaskSourceTheme.taskBackground.image, replacedTaskSourceName);
  await assert.rejects(
    fs.stat(path.join(largeTaskSourceDirectory, replacedTaskSourceName)),
    { code: "ENOENT" },
    "replaced task source assets must be removed as orphans after commit",
  );

  const v2UpdatePath = await writeRequest(
    "v2-update.json",
    v2RequestFor("update", {
      libraryID: v2Created.id,
      name: "更新后的设计师主题",
      image: mislabeledJPEG,
    }),
  );
  const v2Updated = await runTransaction(v2UpdatePath);
  assert.equal(v2Updated.id, v2Created.id);
  const updatedV2Theme = JSON.parse(await fs.readFile(path.join(v2Directory, "theme.json"), "utf8"));
  assert.equal(updatedV2Theme.name, "更新后的设计师主题");
  assert.match(updatedV2Theme.image, /^art-[0-9a-f]{64}\.jpg$/);
  assert.match(updatedV2Theme.composition.layers[0].asset, /^art-[0-9a-f]{64}\.jpg$/);
  assert.equal(
    (await fs.readdir(path.join(stateRoot, "themes"))).some((name) => name.includes(".backup-")),
    false,
    "successful atomic replacement must remove its backup directory",
  );

  const v2DuplicatePath = await writeRequest(
    "v2-duplicate-standard.json",
    v2RequestFor("duplicate", { libraryID: "preset-source", name: "标准主题的设计师副本" }),
  );
  const v2Duplicated = await runTransaction(v2DuplicatePath);
  const v2DuplicatedTheme = JSON.parse(await fs.readFile(
    path.join(stateRoot, "themes", v2Duplicated.id, "theme.json"),
    "utf8",
  ));
  assert.equal(v2DuplicatedTheme.schemaVersion, 2);
  assert.equal(v2DuplicatedTheme.brandSubtitle, "PRESET BRAND");
  assert.equal(v2DuplicatedTheme.tagline, "Preset tagline");

  const missingSourcePath = await writeRequest(
    "missing-source.json",
    requestFor("duplicate", {
      libraryID: "preset-missing",
      colorsMode: "inherit",
      effectsMode: "inherit",
    }),
  );
  await assert.rejects(runTransaction(missingSourcePath), /Theme not found/);

  console.log("PASS: theme create, update, duplicate, hashing, and rollback transactions are safe.");
} finally {
  await fs.rm(tempRoot, { recursive: true, force: true });
}
