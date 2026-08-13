import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { spawn } from "node:child_process";
import { createHash } from "node:crypto";

const here = path.dirname(fileURLToPath(import.meta.url));
const macosRoot = path.resolve(here, "..");
const stageScript = path.join(macosRoot, "scripts", "stage-theme.mjs");
const fixtureAsset = path.join(macosRoot, "assets", "portal-hero.png");
const tempRoot = await fs.mkdtemp(path.join("/tmp", "codex-dream-skin-stage-"));

function runStage(source, stage) {
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [stageScript, source, stage], {
      stdio: ["ignore", "pipe", "pipe"],
    });
    let stdout = "";
    let stderr = "";
    child.stdout.on("data", (chunk) => { stdout += chunk; });
    child.stderr.on("data", (chunk) => { stderr += chunk; });
    child.once("error", reject);
    child.once("close", (code) => {
      if (code === 0) resolve(stdout);
      else reject(new Error(stderr || `stage-theme exited with ${code}`));
    });
  });
}

try {
  const source = path.join(tempRoot, "themes", "preset-race");
  const stage = path.join(tempRoot, "stage");
  await fs.mkdir(source, { recursive: true });
  await fs.mkdir(stage);
  await fs.copyFile(fixtureAsset, path.join(source, "background-a.png"));
  await fs.writeFile(
    path.join(source, "theme.json"),
    `${JSON.stringify({ schemaVersion: 1, id: "preset-race", name: "A", image: "background-a.png" })}\n`,
  );

  const imageName = await runStage(source, stage);
  assert.match(imageName, /^art-[0-9a-f]{64}\.png$/);
  const stagedConfig = JSON.parse(await fs.readFile(path.join(stage, "theme.json"), "utf8"));
  assert.equal(stagedConfig.image, imageName);
  const stagedBeforeMutation = await fs.readFile(path.join(stage, imageName));

  // A source edit after staging must not change the pair that is about to be
  // published. This is the regression for switch-theme's old copy-after-
  // validation TOCTOU window.
  await fs.copyFile(fixtureAsset, path.join(source, "background-b.png"));
  await fs.writeFile(
    path.join(source, "theme.json"),
    `${JSON.stringify({ schemaVersion: 1, id: "preset-race", name: "B", image: "background-b.png" })}\n`,
  );
  await fs.writeFile(path.join(source, "background-a.png"), Buffer.from("changed-after-stage"));
  assert.deepEqual(await fs.readFile(path.join(stage, imageName)), stagedBeforeMutation);
  assert.equal(JSON.parse(await fs.readFile(path.join(stage, "theme.json"), "utf8")).name, "A");

  const layered = path.join(tempRoot, "themes", "preset-layered");
  const layeredStage = path.join(tempRoot, "layered-stage");
  await fs.mkdir(layered);
  await fs.mkdir(layeredStage);
  for (const name of ["home-hero.png", "home-background.png", "task-background.png"]) {
    await fs.copyFile(fixtureAsset, path.join(layered, name));
  }
  await fs.writeFile(path.join(layered, "theme.json"), `${JSON.stringify({
    schemaVersion: 1,
    id: "preset-layered",
    name: "Layered",
    image: "home-background.png",
    artworks: {
      homeHero: { image: "home-hero.png", focusX: 0.8, focusY: 0.4, zoom: 1 },
      homeBackground: { image: "home-background.png", focusX: 0.6, focusY: 0.5, zoom: 1.75 },
      taskBackground: { image: "task-background.png", focusX: 0.3, focusY: 0.7, zoom: 3 },
    },
  })}\n`);
  const layeredImageName = await runStage(layered, layeredStage);
  assert.match(layeredImageName, /^art-[0-9a-f]{64}\.png$/);
  const stagedLayeredConfig = JSON.parse(
    await fs.readFile(path.join(layeredStage, "theme.json"), "utf8"),
  );
  assert.deepEqual(
    Object.fromEntries(Object.entries(stagedLayeredConfig.artworks).map(([role, artwork]) => [role, artwork.zoom])),
    { homeHero: 1, homeBackground: 1.75, taskBackground: 3 },
    "Staging must preserve each artwork's independent zoom.",
  );
  assert.equal(stagedLayeredConfig.image, layeredImageName);
  assert.deepEqual(
    new Set(Object.values(stagedLayeredConfig.artworks).map((artwork) => artwork.image)),
    new Set([layeredImageName]),
    "Identical layered artwork bytes should share one content-addressed file.",
  );
  const stagedLayered = new Map();
  for (const name of new Set(Object.values(stagedLayeredConfig.artworks).map((artwork) => artwork.image))) {
    stagedLayered.set(name, await fs.readFile(path.join(layeredStage, name)));
  }
  await fs.writeFile(path.join(layered, "task-background.png"), Buffer.from("changed-after-stage"));
  for (const [name, bytes] of stagedLayered) {
    assert.deepEqual(await fs.readFile(path.join(layeredStage, name)), bytes,
      `Staged layered artwork changed after source mutation: ${name}`);
  }

  const v2Source = path.join(tempRoot, "themes", "custom-designer-stage");
  const v2Stage = path.join(tempRoot, "designer-stage");
  await fs.mkdir(v2Source);
  await fs.mkdir(v2Stage);
  const v2Digest = createHash("sha256").update(await fs.readFile(fixtureAsset)).digest("hex");
  const v2RuntimeName = `art-${v2Digest}.png`;
  const v2LayerName = v2RuntimeName;
  const v2TaskSourceBytes = Buffer.concat([
    await fs.readFile(fixtureAsset),
    Buffer.alloc(34 * 1024 * 1024 - (await fs.stat(fixtureAsset)).size, 5),
  ]);
  const v2TaskSourceDigest = createHash("sha256").update(v2TaskSourceBytes).digest("hex");
  const v2TaskSourceName = `art-${v2TaskSourceDigest}.png`;
  await fs.copyFile(fixtureAsset, path.join(v2Source, v2RuntimeName));
  await fs.copyFile(fixtureAsset, path.join(v2Source, v2LayerName));
  await fs.writeFile(path.join(v2Source, v2TaskSourceName), v2TaskSourceBytes);
  const v2Artwork = { image: v2RuntimeName, focusX: 0.5, focusY: 0.5, zoom: 1 };
  const v2Variant = {
    artworks: {
      homeHero: v2Artwork,
      homeBackground: v2Artwork,
      suggestionCards: v2Artwork,
      composer: v2Artwork,
      sidebar: v2Artwork,
    },
    decorations: { homeHeaderBadge: { image: v2RuntimeName, motion: "float" } },
  };
  const v2Geometry = { x: 0.1, y: 0.1, width: 0.5, height: 0.5 };
  await fs.writeFile(path.join(v2Source, "theme.json"), `${JSON.stringify({
    schemaVersion: 2,
    kind: "composition",
    id: "custom-designer-stage",
    name: "Designer stage",
    image: v2RuntimeName,
    artworks: {
      homeHero: v2Artwork,
      homeBackground: v2Artwork,
      taskBackground: v2Artwork,
    },
    taskBackground: {
      image: v2TaskSourceName,
      focusX: 0.25,
      focusY: 0.75,
      zoom: 1.5,
    },
    variants: { wide: v2Variant, compact: v2Variant },
    components: {
      layout: {
        heroHeight: 380,
        contentWidth: 1080,
        outerMargin: 32,
        cardGap: 16,
        cardOverlap: 24,
      },
      homeHero: {},
      suggestionCards: {},
      composer: {},
      sidebar: {},
    },
    composition: {
      template: "blank",
      taskBackgroundHidden: true,
      layers: [{
        id: "image-layer",
        type: "image",
        region: "homeHero",
        asset: v2LayerName,
        background: true,
        wide: v2Geometry,
        compact: v2Geometry,
      }, {
        id: "task-image-layer",
        type: "image",
        region: "taskBackground",
        asset: v2LayerName,
        wide: v2Geometry,
        compact: v2Geometry,
      }],
    },
  })}\n`);
  const stagedV2Image = await runStage(v2Source, v2Stage);
  assert.match(stagedV2Image, /^art-[0-9a-f]{64}\.png$/);
  const stagedV2 = JSON.parse(await fs.readFile(path.join(v2Stage, "theme.json"), "utf8"));
  assert.equal(stagedV2.schemaVersion, 2);
  assert.equal(stagedV2.kind, "composition");
  assert.equal(stagedV2.variants.wide.artworks.homeHero.image, stagedV2Image);
  assert.equal(stagedV2.variants.wide.artworks.suggestionCards.image, stagedV2Image);
  assert.equal(stagedV2.variants.compact.artworks.composer.image, stagedV2Image);
  assert.equal(stagedV2.variants.compact.artworks.sidebar.image, stagedV2Image);
  assert.equal(stagedV2.variants.compact.decorations.homeHeaderBadge.image, stagedV2Image);
  assert.equal(stagedV2.composition.layers[0].asset, stagedV2Image);
  assert.equal(stagedV2.composition.layers[0].background, true);
  assert.equal(stagedV2.composition.layers[1].region, "taskBackground");
  assert.equal(stagedV2.composition.layers[1].asset, stagedV2Image);
  assert.equal(stagedV2.composition.layers[1].background, undefined);
  assert.equal(stagedV2.composition.taskBackgroundHidden, true,
    "Staging must preserve the task-background visibility contract.");
  assert.equal(stagedV2.taskBackground.image, v2TaskSourceName);
  assert.ok((await fs.stat(path.join(v2Stage, v2TaskSourceName))).size > 32 * 1024 * 1024);
  assert.deepEqual(
    (await fs.readdir(v2Stage)).sort(),
    [stagedV2Image, v2TaskSourceName, "theme.json"].sort(),
    "v2 staging must copy editable task sources without charging them to the runtime limit",
  );
  await fs.writeFile(path.join(v2Source, v2RuntimeName), Buffer.from("tampered-v2-asset"));
  const tamperedV2Stage = path.join(tempRoot, "designer-tampered-stage");
  await fs.mkdir(tamperedV2Stage);
  await assert.rejects(runStage(v2Source, tamperedV2Stage), /content hash does not match/);

  const outside = path.join(tempRoot, "outside.png");
  await fs.copyFile(fixtureAsset, outside);
  const traversal = path.join(tempRoot, "traversal");
  await fs.mkdir(traversal);
  await fs.writeFile(
    path.join(traversal, "theme.json"),
    `${JSON.stringify({ schemaVersion: 1, id: "bad", image: "../outside.png" })}\n`,
  );
  const traversalStage = path.join(tempRoot, "traversal-stage");
  await fs.mkdir(traversalStage);
  await assert.rejects(runStage(traversal, traversalStage), /inside its theme directory/);

  const symlink = path.join(tempRoot, "symlink");
  await fs.mkdir(symlink);
  await fs.symlink(outside, path.join(symlink, "background.png"));
  await fs.writeFile(
    path.join(symlink, "theme.json"),
    `${JSON.stringify({ schemaVersion: 1, id: "bad-link", image: "background.png" })}\n`,
  );
  const symlinkStage = path.join(tempRoot, "symlink-stage");
  await fs.mkdir(symlinkStage);
  await assert.rejects(runStage(symlink, symlinkStage), /symbolic link/);

  const aggregate = path.join(tempRoot, "aggregate");
  const aggregateStage = path.join(tempRoot, "aggregate-stage");
  await fs.mkdir(aggregate);
  await fs.mkdir(aggregateStage);
  for (const [index, name] of ["home-hero.png", "home-background.png", "task-background.png"].entries()) {
    await fs.writeFile(path.join(aggregate, name), Buffer.alloc(11 * 1024 * 1024, index + 1));
  }
  await fs.writeFile(path.join(aggregate, "theme.json"), `${JSON.stringify({
    schemaVersion: 1,
    id: "aggregate",
    image: "home-background.png",
    artworks: {
      homeHero: { image: "home-hero.png" },
      homeBackground: { image: "home-background.png" },
      taskBackground: { image: "task-background.png" },
    },
  })}\n`);
  await assert.rejects(runStage(aggregate, aggregateStage), /larger than 33554432 bytes in total/);

  console.log("PASS: theme staging snapshots stable, contained single and layered artwork packs.");
} finally {
  await fs.rm(tempRoot, { recursive: true, force: true });
}
