import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { spawn } from "node:child_process";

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
  assert.equal(imageName, "background-a.png");
  const stagedConfig = JSON.parse(await fs.readFile(path.join(stage, "theme.json"), "utf8"));
  assert.equal(stagedConfig.image, "background-a.png");
  const stagedBeforeMutation = await fs.readFile(path.join(stage, "background-a.png"));

  // A source edit after staging must not change the pair that is about to be
  // published. This is the regression for switch-theme's old copy-after-
  // validation TOCTOU window.
  await fs.copyFile(fixtureAsset, path.join(source, "background-b.png"));
  await fs.writeFile(
    path.join(source, "theme.json"),
    `${JSON.stringify({ schemaVersion: 1, id: "preset-race", name: "B", image: "background-b.png" })}\n`,
  );
  await fs.writeFile(path.join(source, "background-a.png"), Buffer.from("changed-after-stage"));
  assert.deepEqual(await fs.readFile(path.join(stage, "background-a.png")), stagedBeforeMutation);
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
  assert.equal(await runStage(layered, layeredStage), "home-background.png");
  const stagedLayeredConfig = JSON.parse(
    await fs.readFile(path.join(layeredStage, "theme.json"), "utf8"),
  );
  assert.deepEqual(
    Object.fromEntries(Object.entries(stagedLayeredConfig.artworks).map(([role, artwork]) => [role, artwork.zoom])),
    { homeHero: 1, homeBackground: 1.75, taskBackground: 3 },
    "Staging must preserve each artwork's independent zoom.",
  );
  const stagedLayered = new Map();
  for (const name of ["home-hero.png", "home-background.png", "task-background.png"]) {
    stagedLayered.set(name, await fs.readFile(path.join(layeredStage, name)));
  }
  await fs.writeFile(path.join(layered, "task-background.png"), Buffer.from("changed-after-stage"));
  for (const [name, bytes] of stagedLayered) {
    assert.deepEqual(await fs.readFile(path.join(layeredStage, name)), bytes,
      `Staged layered artwork changed after source mutation: ${name}`);
  }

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
  for (const name of ["home-hero.png", "home-background.png", "task-background.png"]) {
    await fs.writeFile(path.join(aggregate, name), Buffer.alloc(11 * 1024 * 1024, 1));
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
