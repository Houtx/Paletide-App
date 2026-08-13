import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";
import { earlyPayloadFor, verificationExpression } from "../scripts/injector.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const injectorPath = path.resolve(here, "../scripts/injector.mjs");
const source = await fs.readFile(injectorPath, "utf8");

for (const variable of [
  "--dream-skin-home-hero-art",
  "--dream-skin-home-background-art",
  "--dream-skin-task-background-art",
  "--dream-skin-suggestion-cards-art",
  "--dream-skin-composer-art",
  "--dream-skin-sidebar-art",
  "--ds-home-hero-zoom",
  "--ds-home-background-zoom",
  "--ds-task-background-zoom",
  "--ds-home-hero-size",
  "--ds-home-background-size",
  "--ds-task-background-size",
]) {
  assert.match(
    source,
    new RegExp(`removeProperty\\('${variable}'\\)`),
    `Fallback removal must clear ${variable}.`,
  );
}
for (const marker of [
  "codex-dream-skin-effects",
  "data-dream-effects",
  "data-dream-surface-material",
  "data-dream-glow",
  "data-dream-motion",
  "data-dream-effects-paused",
  "data-dream-route",
  "--ds-surface-opacity",
  "--ds-glow-intensity",
  "--ds-motion-intensity",
  "--ds-home-hero-art-opacity",
  "--ds-task-background-art-scrim",
  "codex-dream-skin-home-header-badge",
  "codex-dream-skin-composer-corner-decal",
  "data-dream-composition",
  "data-dream-composition-layout",
  "data-dream-composition-degraded",
  "data-dream-component-home-hero-material",
  "data-dream-component-suggestion-cards-glow",
  "--ds-composition-hero-height",
  "--ds-composition-card-overlap",
  "--ds-home-hero-surface-opacity",
  "--ds-suggestion-cards-surface-radius",
  "--ds-composer-glow-intensity",
  "--ds-sidebar-surface-shadow",
]) {
  assert.ok(source.includes(marker), `Fallback removal must clear ${marker}.`);
}

function createFixture() {
  const observers = [];
  const timers = new Map();
  let nextTimer = 1;
  const markers = { shell: false, sidebar: false };
  const context = {
    window: { installs: [] },
    document: {
      documentElement: {},
      querySelector(selector) {
        if (selector === "main.main-surface") return markers.shell ? {} : null;
        if (selector === "aside.app-shell-left-panel") return markers.sidebar ? {} : null;
        return null;
      },
    },
    MutationObserver: class {
      constructor(callback) {
        this.callback = callback;
        this.connected = true;
        observers.push(this);
      }
      observe() {}
      disconnect() { this.connected = false; }
    },
    setTimeout(callback) {
      const id = nextTimer++;
      timers.set(id, callback);
      return id;
    },
    clearTimeout(id) { timers.delete(id); },
  };
  return { context, markers, observers };
}

const guarded = createFixture();
vm.runInNewContext(earlyPayloadFor('window.installs.push("guarded")', "guarded"), guarded.context);
assert.deepEqual(guarded.context.window.installs, [], "Auxiliary app targets must remain untouched.");
guarded.markers.shell = true;
guarded.observers[0].callback([]);
assert.deepEqual(guarded.context.window.installs, [], "A main surface without the Codex sidebar is not sufficient.");

const generations = createFixture();
vm.runInNewContext(earlyPayloadFor('window.installs.push("old")', "old"), generations.context);
vm.runInNewContext(earlyPayloadFor('window.installs.push("new")', "new"), generations.context);
generations.markers.shell = true;
generations.markers.sidebar = true;
for (const observer of generations.observers) observer.callback([]);
assert.deepEqual(
  generations.context.window.installs,
  ["new"],
  "A stale early script must yield to the newest watcher generation.",
);
assert.equal(generations.context.window.__CODEX_DREAM_SKIN_EARLY_APPLIED__, "new");

const verifySource = verificationExpression();
const versionMatch = verifySource.match(/result\.version === ("[^"]+")/);
assert.ok(versionMatch, "The verification expression must pin the active renderer version.");
const currentVersion = JSON.parse(versionMatch[1]);

function createVerificationFixture({
  installed = true,
  stylePresent = true,
  styleVersion = currentVersion,
  shellMode = "dark",
  artConfigured = true,
  shellVisible = true,
  sidebarVisible = true,
  overflowX = false,
  legacyPointerEvents = null,
} = {}) {
  const visibleNode = (visible) => ({
    getBoundingClientRect() {
      return visible
        ? { x: 0, y: 0, width: 900, height: 700 }
        : { x: 0, y: 0, width: 0, height: 0 };
    },
    computedStyle: { display: visible ? "block" : "none", visibility: "visible" },
  });
  const shell = visibleNode(shellVisible);
  const sidebar = visibleNode(sidebarVisible);
  const style = stylePresent ? { dataset: { dreamSkinVersion: styleVersion } } : null;
  const legacyChrome = legacyPointerEvents === null
    ? null
    : { computedStyle: { display: "block", visibility: "visible", pointerEvents: legacyPointerEvents } };
  const root = {
    classList: { contains: (name) => name === "codex-dream-skin" && installed },
    getAttribute: (name) => name === "data-dream-shell" ? shellMode : null,
    style: {
      getPropertyValue: (name) => name === "--dream-skin-art" && artConfigured ? 'url("blob:theme")' : "",
    },
    clientWidth: 1000,
    scrollWidth: overflowX ? 1001 : 1000,
    clientHeight: 700,
    scrollHeight: 700,
  };
  const document = {
    documentElement: root,
    getElementById(id) {
      if (id === "codex-dream-skin-style") return style;
      if (id === "codex-dream-skin-chrome") return legacyChrome;
      return null;
    },
    querySelector(selector) {
      if (selector === "main.main-surface") return shell;
      if (selector === "aside.app-shell-left-panel") return sidebar;
      return null;
    },
  };
  return {
    document,
    window: { __CODEX_DREAM_SKIN_STATE__: { version: currentVersion } },
    innerWidth: 1000,
    innerHeight: 700,
    getComputedStyle(node) {
      return { pointerEvents: "auto", display: "block", visibility: "visible", ...node.computedStyle };
    },
  };
}

const verifiedWithoutDecoration = vm.runInNewContext(verifySource, createVerificationFixture());
assert.equal(verifiedWithoutDecoration.pass, true, "The current renderer must verify without the retired chrome decoration.");
assert.equal(verifiedWithoutDecoration.legacyChromeSafe, true);
assert.equal(Object.hasOwn(verifiedWithoutDecoration, "chromePresent"), false);
assert.equal(Object.hasOwn(verifiedWithoutDecoration, "chromePointerEvents"), false);

for (const [label, options] of [
  ["theme root class", { installed: false }],
  ["versioned style marker", { styleVersion: "stale" }],
  ["shell appearance marker", { shellMode: null }],
  ["theme artwork variable", { artConfigured: false }],
  ["visible native main surface", { shellVisible: false }],
  ["visible native sidebar", { sidebarVisible: false }],
  ["horizontal overflow guard", { overflowX: true }],
  ["legacy decoration input safety", { legacyPointerEvents: "auto" }],
]) {
  const result = vm.runInNewContext(verifySource, createVerificationFixture(options));
  assert.equal(result.pass, false, `Verification must retain the ${label} requirement.`);
}
assert.equal(
  vm.runInNewContext(
    verifySource,
    createVerificationFixture({ legacyPointerEvents: "none" }),
  ).pass,
  true,
  "A harmless legacy decoration may remain during an in-place upgrade.",
);

const discoveryStart = source.indexOf("record.earlyScriptId = await registerEarly");
const probeStart = source.indexOf("const probe = await waitForCodexProbe", discoveryStart);
assert.ok(discoveryStart >= 0 && probeStart > discoveryStart, "Early registration must happen before full shell probing.");
assert.match(
  source,
  /finally\s*\{[\s\S]*Promise\.all\(\[\.\.\.sessions\.values\(\)\][\s\S]*removeEarly\(record\)/,
  "Watcher shutdown must unregister persistent Page scripts before closing CDP sessions.",
);
assert.match(
  source,
  /const earlyApplied = await session\.evaluate\([\s\S]*if \(!earlyApplied\) \{[\s\S]*applyToSession/,
  "The watcher must not run the full payload twice after a successful early install.",
);

const flushStart = source.indexOf("async function flushStandardStreams()");
const cliStart = source.indexOf(
  "if (canonicalEntrypoint(process.argv[1]) === canonicalEntrypoint(scriptPath))",
);
assert.ok(flushStart >= 0 && cliStart > flushStart, "The injector CLI lifecycle helpers must remain discoverable.");
const flushSource = source.slice(flushStart, cliStart);
const cliSource = source.slice(cliStart);
assert.match(
  flushSource,
  /Promise\.all\(\[flush\(process\.stdout\), flush\(process\.stderr\)\]\);/,
  "One-shot commands must wait for both stdout and stderr before exiting.",
);
assert.match(
  cliSource,
  /else if \(options\.mode === "watch"\) \{\s*persistent = true;\s*await runWatch\(options\);\s*\}/,
  "Watch mode must remain persistent.",
);
assert.equal(
  [...cliSource.matchAll(/persistent = true;/g)].length,
  1,
  "Only watch mode may opt out of the one-shot exit path.",
);
assert.match(
  cliSource,
  /if \(!persistent\) \{[\s\S]*await flushStandardStreams\(\);\s*process\.exit\(process\.exitCode \?\? 0\);\s*\}/,
  "Every non-watch mode must flush its result and terminate explicitly.",
);

const symlinkRoot = await fs.mkdtemp(path.join("/tmp", "paletide-injector-entry-"));
try {
  const symlinkPath = path.join(symlinkRoot, "injector-link.mjs");
  await fs.symlink(injectorPath, symlinkPath);
  const linkedRun = spawnSync(process.execPath, [
    symlinkPath,
    "--check-payload",
    "--theme-dir",
    path.resolve(here, "../presets/preset-midnight-aurora"),
  ], { encoding: "utf8", timeout: 10_000 });
  assert.equal(linkedRun.status, 0, linkedRun.stderr || "Symlinked injector entrypoint failed.");
  const linkedPayload = JSON.parse(linkedRun.stdout);
  assert.equal(linkedPayload.pass, true, "A symlinked injector entrypoint must execute normally.");
} finally {
  await fs.rm(symlinkRoot, { recursive: true, force: true });
}

const v2Root = await fs.mkdtemp(path.join("/tmp", "paletide-injector-v2-"));
try {
  const fixture = path.resolve(here, "../assets/portal-hero.png");
  const fixtureBytes = await fs.readFile(fixture);
  const imageName = `art-${createHash("sha256").update(fixtureBytes).digest("hex")}.png`;
  await fs.copyFile(fixture, path.join(v2Root, imageName));
  const artwork = { image: imageName, focusX: 0.5, focusY: 0.5, zoom: 1 };
  const variant = {
    artworks: {
      homeHero: artwork,
      homeBackground: artwork,
      suggestionCards: artwork,
      composer: artwork,
      sidebar: artwork,
    },
    decorations: {
      homeHeaderBadge: { image: imageName, opacity: 0.8, motion: "float" },
      composerCornerDecal: { image: imageName, motion: "pulse" },
    },
  };
  const geometry = { x: 0.1, y: 0.1, width: 0.5, height: 0.5 };
  await fs.writeFile(path.join(v2Root, "theme.json"), `${JSON.stringify({
    schemaVersion: 2,
    kind: "composition",
    id: "custom-injector-v2",
    name: "Injector v2",
    image: imageName,
    artworks: {
      homeHero: artwork,
      homeBackground: artwork,
      taskBackground: artwork,
    },
    variants: { wide: variant, compact: variant },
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
      template: "neonStage",
      taskBackgroundHidden: true,
      layers: [{
        id: "editable-source",
        type: "image",
        region: "homeHero",
        asset: imageName,
        background: true,
        wide: geometry,
        compact: geometry,
      }],
    },
  })}\n`);
  const checked = spawnSync(process.execPath, [
    injectorPath,
    "--check-payload",
    "--theme-dir",
    v2Root,
  ], { encoding: "utf8", timeout: 10_000 });
  assert.equal(checked.status, 0, checked.stderr || "v2 injector payload check failed.");
  const result = JSON.parse(checked.stdout);
  assert.equal(result.version, "2.0.0");
  assert.equal(result.schemaVersion, 2);
  assert.equal(result.kind, "composition");
  assert.equal(result.variants.wide.decorations.homeHeaderBadge.motion, "float");
  assert.equal(result.components.layout.heroHeight, 380);
  assert.deepEqual(
    result.composition,
    { template: "neonStage", taskBackgroundHidden: true },
    "Only the task-background visibility contract, never editable source layers, may enter the renderer payload."
  );
  assert.equal(typeof result.artworkVariants.wide.roles.homeHero, "string");
  assert.equal(typeof result.artworkVariants.wide.roles.suggestionCards, "string");
  assert.equal(typeof result.artworkVariants.compact.roles.composer, "string");
  assert.equal(typeof result.artworkVariants.compact.roles.sidebar, "string");
  assert.equal(typeof result.artworkVariants.compact.decorations.composerCornerDecal, "string");
  assert.equal(
    result.artworkVariants.wide.roles.homeHero,
    result.artworkVariants.compact.decorations.homeHeaderBadge,
    "identical variant assets must share a payload key",
  );
  await fs.writeFile(path.join(v2Root, imageName), Buffer.from("tampered-v2-runtime"));
  const tampered = spawnSync(process.execPath, [
    injectorPath,
    "--check-payload",
    "--theme-dir",
    v2Root,
  ], { encoding: "utf8", timeout: 10_000 });
  assert.notEqual(tampered.status, 0, "v2 injector must reject content-address mismatch");
  assert.match(tampered.stderr, /content hash does not match/);
} finally {
  await fs.rm(v2Root, { recursive: true, force: true });
}

console.log("PASS: injection bootstrap and one-shot exit safeguards are intact.");
