import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const macosRoot = path.resolve(here, "..");
const template = await fs.readFile(path.join(macosRoot, "assets", "renderer-inject.js"), "utf8");
const css = await fs.readFile(path.join(macosRoot, "assets", "dream-skin.css"), "utf8");

assert.doesNotMatch(
  css,
  /main\.main-surface\s*>\s*header\.app-header-tint\s*\{[^}]*\b(?:position|z-index)\s*:/,
  "The skin must preserve Codex's native fixed header so the side-panel toggle remains reachable.",
);
assert.doesNotMatch(
  css,
  /main\.main-surface:not\(\.dream-skin-home-shell\)\s*>\s*\*\s*\{[^}]*\bposition\s*:/,
  "Task-route child layering must not overwrite the native header position.",
);

assert.doesNotMatch(
  css,
  /background-image:\s*var\(--dream-skin-art\),\s*var\(--dream-skin-art\)/,
  "The home hero must not stack duplicate copies of the selected image.",
);
assert.match(
  css,
  /\.dream-skin-home \.group\\\/home-suggestions button > span:first-child > span:first-child\s*\{[^}]*justify-content:\s*center !important;/,
  "Home suggestion icons must remain centered inside their fixed circular frames.",
);
assert.match(
  css,
  /\.dream-skin-home \.group\\\/home-suggestions button > span:last-child > \[id\]\s*\{[^}]*color:\s*var\(--ds-text\) !important;/,
  "Home suggestion titles must use the active theme foreground instead of stale native tokens.",
);
assert.match(
  css,
  /data-dream-art-safe="left"[\s\S]{0,140}--ds-art-position:\s*100% var\(--ds-focus-y\);/,
  "A left text-safe image must preserve its right-side subject on narrower windows.",
);
assert.doesNotMatch(
  css,
  /background-size:\s*auto 100% !important;/,
  "Wide home artwork must not leave an unpainted half-card by fitting only to height.",
);
assert.doesNotMatch(
  css,
  /background-size:\s*100% 100%,\s*100% 100%,\s*100% auto;/,
  "Wide task artwork must cover the full route instead of ending above the composer.",
);
assert.match(
  css,
  /\.dream-skin-home\s*>\s*div:first-child\s*>\s*div:first-child\s*>\s*div:first-child\s*\{[^}]*aspect-ratio:\s*28 \/ 5;/,
  "The live home hero must use the same 5.6:1 crop contract as Paletide's editor.",
);
assert.doesNotMatch(
  css,
  /data-dream-art-wide/,
  "Legacy hero metadata must not leak home-hero aspect state into another artwork role.",
);
assert.match(
  css,
  /data-dream-art-task-mode="ambient"[\s\S]{0,500}data-dream-task-background-wide="true"[\s\S]{0,160}body\s*\{[\s\S]{0,500}background-image:\s*var\(--dream-skin-task-background-art,[\s\S]{0,160}background-size:\s*var\(--ds-task-background-size\) !important;/,
  "Wide ambient task artwork should cover the full application window.",
);
assert.match(
  css,
  /main\.main-surface:not\(\.dream-skin-home-shell\)::before\s*\{[^}]*background-image:\s*var\(--dream-skin-task-background-art,[^}]*transform:\s*scale\(var\(--ds-task-background-zoom\)\);[^}]*transform-origin:\s*var\(--ds-task-background-position\);/s,
  "Task zoom must transform only the independent artwork layer around its focal point.",
);
assert.match(
  css,
  /main\.main-surface:not\(\.dream-skin-home-shell\)::after\s*\{[^}]*background-image:\s*var\(--ds-task-fade\),\s*var\(--ds-task-shade\);/s,
  "Task readability gradients must remain on an unscaled layer.",
);
assert.match(
  css,
  /dream-skin-home[^}]*background-size:\s*var\(--ds-home-hero-size\) !important;/s,
  "The home hero must use its role-specific cover-and-zoom size.",
);
assert.match(
  css,
  /data-dream-task-mode="banner"[\s\S]{0,220}main\.main-surface:not\(\.dream-skin-home-shell\)::before\s*\{[\s\S]{0,180}height:\s*clamp\(280px, 46vh, 520px\);/,
  "Banner mode should always keep task artwork in a distinct top region.",
);
assert.doesNotMatch(
  css,
  /data-dream-task-mode="banner"[\s\S]{0,400}data-dream-task-background-wide="true"[\s\S]{0,180}body\s*\{/,
  "Wide banner artwork must not silently fall back to the ambient full-window layout.",
);
assert.match(
  css,
  /data-dream-home-background-wide="true"\]:has\(main\.main-surface\.dream-skin-home-shell\)[\s\S]{0,160}body\s*\{[\s\S]{0,300}background-image:\s*var\(--dream-skin-home-background-art,/,
  "Wide home artwork should use the same full-window image as utility routes.",
);
assert.match(
  css,
  /data-dream-home-background-wide="true"\]:has\(main\.main-surface\.dream-skin-home-shell\)[\s\S]{0,180}body\s*\{[\s\S]{0,260}background-position:\s*var\(--ds-home-background-position\) !important;/,
  "Wide home artwork must honor the configured focal point instead of forcing a centered crop.",
);
assert.match(
  css,
  /data-dream-art-task-mode="ambient"[\s\S]{0,300}data-dream-task-background-wide="true"\]:has\(main\.main-surface:not\(\.dream-skin-home-shell\)\)[\s\S]{0,120}body\s*\{[\s\S]{0,260}background-position:\s*var\(--ds-task-background-position\) !important;/,
  "Wide task artwork must retain the same focal point as the home route.",
);
assert.match(
  css,
  /data-dream-home-background-wide="true"[\s\S]{0,300}has\(main\.main-surface\.dream-skin-home-shell\)[\s\S]{0,160}\.composer-surface-chrome,[\s\S]{0,500}data-dream-task-background-wide="true"[\s\S]{0,250}\.composer-surface-chrome\s*\{[\s\S]{0,500}backdrop-filter:\s*none !important;/,
  "Only the active route's wallpaper should enable the uniform composer surface.",
);
assert.match(
  css,
  /--ds-immersive-composer-solid:\s*rgb\(var\(--ds-panel-rgb\) \/ \.74\);/,
  "The light composer should retain enough transparency to reveal the selected artwork.",
);
assert.match(
  css,
  /data-dream-shell="light"\][\s\S]{0,200}data-dream-home-background-wide="true"[\s\S]{0,300}\.composer-surface-chrome,[\s\S]{0,600}data-dream-task-background-wide="true"[\s\S]{0,300}\.composer-surface-chrome\s*\{[\s\S]{0,400}backdrop-filter:\s*blur\(8px\) saturate\(102%\) !important;/,
  "The translucent light composer should softly separate text from detailed artwork.",
);
const lightTaskTextStart = css.indexOf("/* Native task markdown");
const lightTaskTextEnd = css.indexOf("\n}", lightTaskTextStart) + 2;
assert.ok(lightTaskTextStart >= 0 && lightTaskTextEnd > lightTaskTextStart,
  "The light task prose correction must remain present.");
const lightTaskTextRule = css.slice(lightTaskTextStart, lightTaskTextEnd);
assert.equal((lightTaskTextRule.match(/data-dream-shell="light"/g) || []).length, 2,
  "Every prose selector must be strictly scoped to the light shell.");
assert.equal((lightTaskTextRule.match(/main\.main-surface:not\(\.dream-skin-home-shell\)/g) || []).length, 2,
  "Every prose selector must be strictly scoped to task routes.");
assert.equal((lightTaskTextRule.match(/\.thread-scroll-container/g) || []).length, 2,
  "Every light prose selector must stay inside the thread surface.");
assert.match(
  lightTaskTextRule,
  /_markdownContent_[\s\S]{0,160}_markdownText_[\s\S]{0,160}_inlineMarkdown_/,
  "Light task prose must cover markdown containers, text nodes, and inline code.",
);
assert.match(
  lightTaskTextRule,
  /:is\(p, h1, h2, h3, h4, h5, h6, ul, ol, li, blockquote, dl, dt, dd, table, caption, th, td, summary\)[\s\S]{0,120}color:\s*var\(--ds-text\) !important;[\s\S]{0,80}text-shadow:\s*none !important;/,
  "Light task prose must explicitly cover headings, lists, and tables.",
);
assert.doesNotMatch(lightTaskTextRule, /:is\(span, strong|inline-mention-brand-aware/,
  "Light prose must preserve semantic inline mention colors.");
assert.match(lightTaskTextRule,
  /:not\(\[class\*="bg-token-dropdown-background"\] \*, \.thread-diff-virtualized \*, \.composer-surface-chrome \*\)/,
  "Light prose must not recolor resource, diff, or composer surfaces.");
assert.match(
  css,
  /data-dream-shell="light"\][\s\S]{0,120}main\.main-surface:not\(\.dream-skin-home-shell\) \.thread-scroll-container\s*\{[\s\S]{0,520}--color-token-conversation-body:\s*rgb\(var\(--ds-muted-rgb\) \/ \.92\);[\s\S]{0,160}--shimmer-contrast:\s*rgb\(var\(--ds-text-rgb\) \/ \.96\);/,
  "Light task activity text must use the theme's muted foreground without changing floating dark panels.",
);
assert.match(
  css,
  /thread-scroll-container[\s\S]{0,100}\.loading-shimmer-pure-text\s*\{[\s\S]{0,160}--shimmer-text-secondary:[^;]+!important;[\s\S]{0,100}--shimmer-contrast:[^;]+!important;/,
  "Active light task status text must override its element-level dark-shell shimmer tokens.",
);
assert.match(
  css,
  /data-dream-shell="dark"\][\s\S]{0,120}main\.main-surface:not\(\.dream-skin-home-shell\) \.thread-scroll-container\s*\{[\s\S]{0,520}--color-token-conversation-body:\s*rgb\(var\(--ds-muted-rgb\) \/ \.92\);[\s\S]{0,160}--shimmer-contrast:\s*rgb\(var\(--ds-text-rgb\) \/ \.96\);/,
  "Dark task activity text must override Codex's retained electron-light tokens.",
);
assert.match(
  css,
  /data-dream-shell="dark"\][\s\S]{0,180}thread-scroll-container[\s\S]{0,220}text-token-conversation-body[\s\S]{0,240}:not\(\[class\*="bg-token-dropdown-background"\] \*\)[\s\S]{0,220}color:\s*rgb\(var\(--ds-muted-rgb\) \/ \.92\) !important;/,
  "Dark task metadata must remain readable without recoloring light resource cards.",
);
assert.match(
  css,
  /data-dream-shell="dark"\][\s\S]{0,180}thread-scroll-container[\s\S]{0,120}text-token-text-tertiary[\s\S]{0,420}color:\s*rgb\(var\(--ds-muted-rgb\) \/ \.72\) !important;/,
  "Dark task timestamps must remain subordinate to primary activity text.",
);
assert.match(
  css,
  /data-dream-shell="dark"\][\s\S]{0,180}button\[class\*="_chip_"\][\s\S]{0,220}background:\s*rgb\(var\(--ds-panel-2-rgb\) \/ \.82\) !important;[\s\S]{0,100}color:\s*var\(--ds-muted\) !important;/,
  "Dark task agent chips must use a visible themed surface and foreground.",
);
const darkTaskTextStart = css.indexOf("/* Dark task prose");
const darkTaskTextEnd = css.indexOf("\n}", darkTaskTextStart) + 2;
assert.ok(darkTaskTextStart >= 0 && darkTaskTextEnd > darkTaskTextStart,
  "The dark task prose correction must remain present.");
const darkTaskTextRule = css.slice(darkTaskTextStart, darkTaskTextEnd);
assert.equal((darkTaskTextRule.match(/data-dream-shell="dark"/g) || []).length, 2,
  "Every dark prose selector must be strictly scoped to the dark shell.");
assert.equal((darkTaskTextRule.match(/html\.electron-light/g) || []).length, 2,
  "Dark prose corrections must only repair Codex's light native chrome.");
assert.equal((darkTaskTextRule.match(/main\.main-surface:not\(\.dream-skin-home-shell\)/g) || []).length, 2,
  "Every dark prose selector must be strictly scoped to task routes.");
assert.equal((darkTaskTextRule.match(/\.thread-scroll-container/g) || []).length, 2,
  "Every dark prose selector must stay inside the thread surface.");
assert.match(
  darkTaskTextRule,
  /_markdownContent_[\s\S]{0,160}_markdownText_[\s\S]{0,160}_inlineMarkdown_/,
  "Dark prose must cover text and inline code without selecting arbitrary nested spans.",
);
assert.match(darkTaskTextRule, /color:\s*var\(--ds-text\) !important;/,
  "Dark prose must use the active theme foreground.");
assert.doesNotMatch(darkTaskTextRule, /:is\(span, strong|inline-mention-brand-aware/,
  "Dark prose must preserve semantic inline mention colors.");
assert.match(darkTaskTextRule,
  /:not\(\[class\*="bg-token-dropdown-background"\] \*, \.thread-diff-virtualized \*, \.composer-surface-chrome \*\)/,
  "Dark prose must not recolor resource, diff, or composer surfaces.");
const lightTaskHeaderStart = css.indexOf("/* Codex can retain dark-shell foreground tokens");
const lightTaskHeaderEnd = css.indexOf("/* A forced dark theme", lightTaskHeaderStart);
assert.ok(lightTaskHeaderStart >= 0 && lightTaskHeaderEnd > lightTaskHeaderStart,
  "The light task header correction must remain present.");
const lightTaskHeaderRules = css.slice(lightTaskHeaderStart, lightTaskHeaderEnd);
assert.equal((lightTaskHeaderRules.match(/data-dream-shell="light"/g) || []).length, 6,
  "Every header selector must be strictly scoped to the light shell.");
assert.equal((lightTaskHeaderRules.match(/main\.main-surface:not\(\.dream-skin-home-shell\)/g) || []).length, 6,
  "Every header selector must be strictly scoped to task routes.");
assert.match(
  lightTaskHeaderRules,
  /header\.app-header-tint[\s\S]{0,500}button:not\(\[class~="bg-token-foreground"\]\)[\s\S]{0,300}\{\s*color:\s*var\(--ds-text\) !important;/,
  "Light task header titles and ordinary button labels must use the theme text color.",
);
assert.match(
  lightTaskHeaderRules,
  /svg:not\(button\[class~="bg-token-foreground"\] \*\)\s*\{\s*color:\s*var\(--ds-muted\) !important;/,
  "Light task header icons must use the theme secondary color.",
);
assert.match(
  lightTaskHeaderRules,
  /:not\(button\[class~="bg-token-foreground"\] \*\)/,
  "Nested content in emphasized header buttons must retain its own foreground.",
);
assert.doesNotMatch(lightTaskHeaderRules, /\.composer-surface-chrome|\b(?:pre|code)\b/i,
  "Header corrections must not target the composer, code, or syntax-token content.");
const darkTaskHeaderStart = css.indexOf("/* A forced dark theme");
const darkTaskHeaderEnd = css.indexOf(
  'html.codex-dream-skin button[class~="bg-token-foreground"]',
  darkTaskHeaderStart,
);
assert.ok(darkTaskHeaderStart >= 0 && darkTaskHeaderEnd > darkTaskHeaderStart,
  "The dark task header correction must remain present.");
const darkTaskHeaderRules = css.slice(darkTaskHeaderStart, darkTaskHeaderEnd);
assert.equal((darkTaskHeaderRules.match(/data-dream-shell="dark"/g) || []).length, 7,
  "Every dark header selector must be strictly scoped to the dark shell.");
assert.equal((darkTaskHeaderRules.match(/html\.electron-light/g) || []).length, 7,
  "Dark header corrections must only repair Codex's light native chrome.");
assert.match(
  darkTaskHeaderRules,
  /header\.app-header-tint[\s\S]{0,600}button:not\(\[class~="bg-token-foreground"\]\):not\(\[class\*="bg-token-bg-fog"\]\)[\s\S]{0,360}\{\s*color:\s*var\(--ds-text\) !important;/,
  "Dark task header titles and ordinary controls must use the theme foreground.",
);
assert.match(
  darkTaskHeaderRules,
  /button\[class\*="bg-token-bg-fog"\]\s*\{\s*color:\s*var\(--color-token-foreground\) !important;/,
  "Light header buttons must retain their native dark foreground.",
);
assert.doesNotMatch(darkTaskHeaderRules, /\.composer-surface-chrome|\b(?:pre|code)\b/i,
  "Dark header corrections must not target the composer or code content.");
assert.match(
  css.slice(lightTaskHeaderEnd),
  /button\[class~="bg-token-foreground"\]\s*\{[\s\S]{0,160}color:\s*var\(--ds-on-accent\) !important;/,
  "Emphasized send and stop controls must keep their dedicated foreground color.",
);
assert.match(
  template,
  /\[class\*="_homeUtilityBar_"\][\s\S]{0,500}dream-skin-home-utility/,
  "The renderer should give the current native home utility bar a stable theme class.",
);
assert.match(
  css,
  /\.dream-skin-home:has\(\.dream-skin-home-utility\)[\s\S]{0,120}\.composer-surface-chrome\s*\{[\s\S]{0,180}border-radius:\s*0 0 22px 22px !important;/,
  "The home utility bar and composer should render as one continuous control.",
);
assert.match(
  css,
  /\.composer-surface-chrome button:not\(\[class~="bg-token-foreground"\]\)[\s\S]{0,100}color:\s*var\(--ds-muted\) !important;/,
  "Composer controls must remain readable when Codex native tokens lag behind a forced dark appearance.",
);
assert.match(
  css,
  /\.composer-surface-chrome button:not\(\[class~="bg-token-foreground"\]\) \*\s*\{[\s\S]{0,80}color:\s*currentColor !important;/,
  "Nested labels inside composer controls must inherit the corrected theme color.",
);
assert.match(
  css,
  /\.composer-surface-chrome p\.placeholder::after\s*\{[\s\S]{0,120}color:\s*rgb\(var\(--ds-muted-rgb\) \/ \.82\) !important;[\s\S]{0,80}opacity:\s*1 !important;/,
  "Composer placeholder text must not inherit a stale native color with double opacity.",
);
assert.match(
  css,
  /header\.app-header-tint\s*\{[\s\S]{0,180}background:\s*transparent !important;/,
  "Wide artwork should not paint a separate opaque header band.",
);
const nativeMainChromeStart = css.indexOf("/* Native main chrome");
const nativeMainChromeEnd = css.indexOf("\n}\n", css.indexOf(
  ".bg-gradient-to-t.from-token-main-surface-primary",
  nativeMainChromeStart,
)) + 3;
assert.ok(nativeMainChromeStart >= 0 && nativeMainChromeEnd > nativeMainChromeStart,
  "The native main chrome correction must remain present.");
const nativeMainChromeRules = css.slice(nativeMainChromeStart, nativeMainChromeEnd);
assert.match(
  nativeMainChromeRules,
  /main\.main-surface \.app-shell-main-content-frame\s*\{[\s\S]{0,80}border-top:\s*0 !important;/,
  "The themed main surface must remove Codex's native light top border.",
);
assert.match(
  nativeMainChromeRules,
  /main\.main-surface \.app-shell-main-content-top-fade\s*\{[\s\S]{0,100}display:\s*none !important;[\s\S]{0,80}background:\s*transparent !important;/,
  "The themed main surface must remove Codex's native light top fade.",
);
assert.match(
  nativeMainChromeRules,
  /\.thread-scroll-container \[data-thread-scroll-footer="true"\][\s\S]{0,80}\.bg-gradient-to-t\.from-token-main-surface-primary\s*\{[\s\S]{0,100}background:\s*transparent !important;/,
  "The task footer must remove the native light fade behind the sticky composer.",
);
assert.doesNotMatch(
  nativeMainChromeRules,
  /data-dream-(?:home|task)-background-wide|data-dream-(?:art-)?task-mode|dream-skin-home-shell/,
  "Native borders and fades must not depend on artwork width or route mode.",
);
assert.match(
  css,
  /div\.sticky:has\(input\[type="text"\]\)[\s\S]{0,100}background:\s*transparent !important;/,
  "Search routes should not retain the native opaque sticky band.",
);
assert.match(
  css,
  /\[class~="bg-token-main-surface-primary"\]\[class~="h-full"\]\[class~="w-full"\][\s\S]{0,100}background:\s*transparent !important;/,
  "Full-size utility route wrappers should not hide the selected artwork.",
);
assert.doesNotMatch(
  template,
  /getBoundingClientRect\s*\(/,
  "The renderer must not force synchronous layout reads while the window is resizing.",
);
assert.doesNotMatch(
  template,
  /new\s+ResizeObserver\s*\(/,
  "The renderer must not continuously observe shell geometry.",
);
assert.match(
  template,
  /if\s*\(!root\.classList\.contains\("codex-dream-skin"\)\)\s*root\.classList\.add\("codex-dream-skin"\)/,
  "The root theme class must be idempotent so its observer cannot wake itself repeatedly.",
);
assert.doesNotMatch(
  css,
  /background-attachment:\s*fixed/i,
  "Theme artwork must not use fixed background attachment during live window resizing.",
);
assert.match(
  css,
  /data-dream-resizing="true"[\s\S]{0,1800}\{\s*backdrop-filter:\s*none !important;\s*\}/,
  "Live resizing must temporarily disable expensive backdrop filters.",
);
assert.match(
  css,
  /data-dream-resizing="true"\]\s*\{[\s\S]{0,300}--dream-skin-home-hero-art:\s*none !important;[\s\S]{0,200}--dream-skin-task-background-art:\s*none !important;/,
  "Live resizing must suspend all large artwork until the trailing resize pass.",
);

function createStyleDeclaration() {
  const values = new Map();
  return {
    values,
    getPropertyValue(name) { return values.get(name) ?? ""; },
    setProperty(name, value) { values.set(name, value); },
    removeProperty(name) { values.delete(name); },
  };
}

function createClassList(initial = []) {
  const values = new Set(initial);
  return {
    values,
    add(...names) { for (const name of names) values.add(name); },
    remove(...names) { for (const name of names) values.delete(name); },
    contains(name) { return values.has(name); },
    toggle(name, enabled) {
      if (enabled) values.add(name);
      else values.delete(name);
    },
  };
}

function createFixture(theme, {
  nativeShell = "light",
  analysisFixture = null,
  analysisCache = null,
} = {}) {
  let fixtureShell = nativeShell;
  const nodes = new Map();
  const attributes = new Map();
  const bodyAttributes = new Map();
  const observers = [];
  const timers = new Map();
  const windowListeners = new Map();
  let nextTimer = 1;
  let nextBlob = 1;
  const rootStyle = createStyleDeclaration();
  const root = {
    className: nativeShell === "dark" ? "electron-dark" : "electron-light",
    classList: createClassList(),
    style: rootStyle,
    appendChild(node) {
      node.parentElement = root;
      if (node.id) nodes.set(node.id, node);
    },
    getAttribute(name) { return attributes.get(name) ?? null; },
    setAttribute(name, value) { attributes.set(name, String(value)); },
    removeAttribute(name) { attributes.delete(name); },
  };
  const body = {
    className: "",
    appendChild(node) {
      node.parentElement = body;
      if (node.id) nodes.set(node.id, node);
    },
    getAttribute(name) { return bodyAttributes.get(name) ?? null; },
    setAttribute(name, value) { bodyAttributes.set(name, String(value)); },
  };
  const shellMain = {
    classList: createClassList(),
  };

  const createElement = (tagName) => {
    if (tagName === "canvas" && analysisFixture) {
      return {
        width: 0,
        height: 0,
        getContext() {
          return {
            drawImage() {},
            getImageData() { return { data: analysisFixture.pixels }; },
          };
        },
      };
    }
    const childNodes = new Map();
    const element = {
      id: "",
      dataset: {},
      style: createStyleDeclaration(),
      classList: createClassList(),
      parentElement: null,
      textContent: "",
      innerHTML: "",
      setAttribute() {},
      querySelector(selector) {
        if (!childNodes.has(selector)) childNodes.set(selector, { textContent: "" });
        return childNodes.get(selector);
      },
      remove() { if (element.id) nodes.delete(element.id); },
    };
    return element;
  };

  const document = {
    documentElement: root,
    head: root,
    body,
    createElement,
    getElementById(id) { return nodes.get(id) ?? null; },
    querySelector(selector) {
      if (selector === "main.main-surface" || selector === "main") return shellMain;
      return null;
    },
    querySelectorAll() { return []; },
  };
  const mediaQuery = {
    matches: false,
    addEventListener() {},
    removeEventListener() {},
  };
  const revokedUrls = [];
  const createdUrls = [];
  const window = {
    addEventListener(name, handler) {
      if (!windowListeners.has(name)) windowListeners.set(name, new Set());
      windowListeners.get(name).add(handler);
    },
    removeEventListener(name, handler) { windowListeners.get(name)?.delete(handler); },
    matchMedia() {
      mediaQuery.matches = fixtureShell === "dark";
      return mediaQuery;
    },
  };
  if (analysisCache) window.__CODEX_DREAM_SKIN_ANALYSIS_CACHE__ = analysisCache;
  if (analysisFixture) {
    window.Image = class {
      naturalWidth = analysisFixture.naturalWidth;
      naturalHeight = analysisFixture.naturalHeight;
      set src(_) { this.onload(); }
    };
  }
  const context = {
    window,
    document,
    MutationObserver: class {
      constructor(callback) {
        this.callback = callback;
        observers.push(this);
      }
      observe() {}
      disconnect() {}
    },
    URL: {
      createObjectURL() {
        const value = `blob:fixture-${nextBlob++}`;
        createdUrls.push(value);
        return value;
      },
      revokeObjectURL(value) { revokedUrls.push(value); },
    },
    Blob,
    Uint8Array,
    atob,
    getComputedStyle() {
      const skinShell = root.classList.contains("codex-dream-skin")
        ? (attributes.get("data-dream-shell") || "dark") : fixtureShell;
      return {
        colorScheme: skinShell,
        backgroundColor: fixtureShell === "dark" ? "rgb(24, 24, 27)" : "rgb(250, 250, 250)",
      };
    },
    setInterval: () => 1,
    clearInterval() {},
    setTimeout(callback, delay) {
      const id = ++nextTimer;
      timers.set(id, { callback, delay });
      return id;
    },
    clearTimeout(id) { timers.delete(id); },
    cancelAnimationFrame() {},
  };
  const payloadFor = (
    nextTheme,
    cssText = ".fixture { color: blue; }",
    nextArtworkPayload = "data:image/png;base64,AA==",
  ) => template
    .replace("__DREAM_SKIN_CSS_JSON__", JSON.stringify(cssText))
    .replace("__DREAM_SKIN_ART_JSON__", JSON.stringify(nextArtworkPayload))
    .replace("__DREAM_SKIN_THEME_JSON__", JSON.stringify(nextTheme))
    .replace("__DREAM_SKIN_VERSION_JSON__", JSON.stringify("test"))
    .replace("__DREAM_SKIN_STYLE_REVISION_JSON__", JSON.stringify(cssText));
  const flushTimers = (maximumDelay = Infinity) => {
    const pending = [...timers.entries()].filter(([, timer]) => timer.delay <= maximumDelay);
    for (const [id, timer] of pending) {
      timers.delete(id);
      timer.callback();
    }
  };

  return {
    attributes,
    body,
    bodyAttributes,
    context,
    createdUrls,
    flushTimers,
    nodes,
    observers,
    payload: payloadFor(theme),
    payloadFor,
    revokedUrls,
    root,
    rootStyle,
    timers,
    window,
    dispatchWindowEvent(name) {
      for (const handler of windowListeners.get(name) ?? []) handler();
    },
    windowListeners,
    setNativeShell(value) { fixtureShell = value; },
  };
}

const defaults = createFixture({
  id: "default-contract",
  appearance: "auto",
  art: { safeArea: "auto", taskMode: "auto" },
});
const defaultResult = vm.runInNewContext(defaults.payload, defaults.context);
assert.equal(defaultResult.installed, true);
assert.equal(defaults.attributes.get("data-dream-shell"), "light");
assert.equal(defaults.attributes.get("data-dream-art-safe-area"), "center");
assert.equal(defaults.attributes.get("data-dream-art-task-mode"), "ambient");
assert.equal(defaults.attributes.get("data-dream-art-ready"), "false");
assert.equal(defaults.attributes.get("data-dream-artwork-layout"), "legacy");
assert.equal(defaults.rootStyle.values.get("--dream-art-position"), "50.00% 50.00%");
assert.equal(defaults.rootStyle.values.get("--dream-skin-home-hero-art"), 'url("blob:fixture-1")');
assert.equal(defaults.rootStyle.values.get("--dream-skin-home-background-art"), 'url("blob:fixture-1")');
assert.equal(defaults.rootStyle.values.get("--dream-skin-task-background-art"), 'url("blob:fixture-1")');
assert.equal(defaults.rootStyle.values.get("--ds-home-hero-zoom"), "1");
assert.equal(defaults.rootStyle.values.get("--ds-home-background-zoom"), "1");
assert.equal(defaults.rootStyle.values.get("--ds-task-background-zoom"), "1");
const defaultMetrics = defaults.window.__CODEX_DREAM_SKIN_STATE__.metrics;
assert.equal(defaultMetrics.rootPasses, 1);
assert.equal(defaultMetrics.routePasses, 1);
assert.equal(defaultMetrics.layoutReads, 0);
assert.equal(defaults.nodes.has("codex-dream-skin-chrome"), false);
for (let index = 0; index < 50; index += 1) defaults.observers[0].callback([]);
assert.equal(defaults.timers.size, 1, "Mutation bursts should coalesce into one scheduled ensure.");
defaults.flushTimers(64);
assert.equal(defaultMetrics.rootPasses, 1, "Subtree mutations must not recompute root theme tokens.");
assert.equal(defaultMetrics.routePasses, 2);
assert.equal(defaultMetrics.layoutReads, 0, "Subtree mutations must not force shell layout reads.");
defaults.observers[1].callback([]);
assert.equal(defaults.timers.size, 0, "A drained native-shell probe must not schedule another ensure pass.");

const layeredTheme = {
  id: "layered-contract",
  appearance: "auto",
  artworkLayout: "layered",
  art: { safeArea: "left", taskMode: "auto", focusX: 0.2, focusY: 0.3 },
  artworks: {
    homeHero: { image: "home-hero.jpg", focusX: 0.8, focusY: 0.4, zoom: 1.25 },
    homeBackground: { image: "home-background.jpg", focusX: 0.6, focusY: 0.55, zoom: 1.75 },
    taskBackground: { image: "task-background.jpg", focusX: 0.35, focusY: 0.7, zoom: 2.4 },
  },
  artworkKeys: { homeHero: "hero", homeBackground: "home", taskBackground: "task" },
  artworkMetadata: {
    homeHero: { width: 3000, height: 1000, ratio: 3, wide: true, aspect: "ultrawide", taskMode: "banner" },
    homeBackground: { width: 1600, height: 1000, ratio: 1.6, wide: false, aspect: "wide", taskMode: "ambient" },
    taskBackground: { width: 1000, height: 1600, ratio: 0.625, wide: false, aspect: "portrait", taskMode: "ambient" },
  },
  artKey: "hero",
  artMetadata: { width: 3000, height: 1000, ratio: 3, wide: true, aspect: "ultrawide", taskMode: "banner" },
};
const layered = createFixture(layeredTheme);
const layeredPayload = {
  assets: {
    hero: "data:image/png;base64,AA==",
    home: "data:image/png;base64,AQ==",
    task: "data:image/png;base64,Ag==",
  },
  roles: { homeHero: "hero", homeBackground: "home", taskBackground: "task" },
};
vm.runInNewContext(layered.payloadFor(layeredTheme, ".layered {}", layeredPayload), layered.context);
assert.equal(layered.attributes.get("data-dream-artwork-layout"), "layered");
assert.equal(layered.attributes.get("data-dream-home-background-wide"), "false");
assert.equal(layered.attributes.get("data-dream-task-background-wide"), "false");
assert.equal(layered.rootStyle.values.get("--dream-skin-home-hero-art"), 'url("blob:fixture-1")');
assert.equal(layered.rootStyle.values.get("--dream-skin-home-background-art"), 'url("blob:fixture-2")');
assert.equal(layered.rootStyle.values.get("--dream-skin-task-background-art"), 'url("blob:fixture-3")');
assert.equal(layered.rootStyle.values.get("--dream-skin-art"), 'url("blob:fixture-2")');
assert.equal(layered.rootStyle.values.get("--ds-home-hero-position"), "80.00% 40.00%");
assert.equal(layered.rootStyle.values.get("--ds-home-background-position"), "60.00% 55.00%");
assert.equal(layered.rootStyle.values.get("--ds-task-background-position"), "35.00% 70.00%");
assert.equal(layered.rootStyle.values.get("--ds-home-hero-zoom"), "1.25");
assert.equal(layered.rootStyle.values.get("--ds-home-background-zoom"), "1.75");
assert.equal(layered.rootStyle.values.get("--ds-task-background-zoom"), "2.4");
assert.equal(layered.rootStyle.values.get("--ds-home-hero-size"), "125% 233.3333%");
assert.equal(layered.rootStyle.values.get("--ds-home-background-size"),
  "max(175vw, 280vh) max(109.375vw, 175vh)");
assert.equal(layered.rootStyle.values.get("--ds-task-background-size"),
  "max(240vw, 150vh) max(384vw, 240vh)");
assert.equal(layered.rootStyle.values.get("--ds-task-banner-clip-top"), "40.8333%");
assert.equal(layered.rootStyle.values.get("--ds-task-banner-clip-bottom"), "17.5%");
assert.equal(layered.window.__CODEX_DREAM_SKIN_STATE__.metrics.analysisRuns, 1,
  "Only the home hero should be analyzed for a layered theme.");
assert.equal(layered.window.__CODEX_DREAM_SKIN_STATE__.cleanup(), true);
for (const variable of [
  "--ds-home-hero-zoom", "--ds-home-background-zoom", "--ds-task-background-zoom",
  "--ds-home-hero-size", "--ds-home-background-size", "--ds-task-background-size",
]) {
  assert.equal(layered.rootStyle.values.has(variable), false, `Cleanup left ${variable} behind.`);
}
assert.deepEqual(layered.revokedUrls.sort(), ["blob:fixture-1", "blob:fixture-2", "blob:fixture-3"]);

const duplicateAssets = createFixture(layeredTheme);
const duplicatePayload = {
  assets: {
    hero: "data:image/png;base64,AA==",
    home: "data:image/png;base64,AA==",
    task: "data:image/png;base64,AA==",
  },
  roles: { homeHero: "hero", homeBackground: "home", taskBackground: "task" },
};
vm.runInNewContext(duplicateAssets.payloadFor(layeredTheme, ".duplicates {}", duplicatePayload), duplicateAssets.context);
assert.deepEqual(duplicateAssets.createdUrls, ["blob:fixture-1"], "Identical artwork bytes must share one Blob URL.");
assert.equal(duplicateAssets.window.__CODEX_DREAM_SKIN_STATE__.cleanup(), true);
assert.deepEqual(duplicateAssets.revokedUrls, ["blob:fixture-1"], "A shared Blob URL must be revoked exactly once.");

const unchangedAssets = createFixture({
  id: "unchanged-assets",
  appearance: "auto",
  art: { safeArea: "auto", taskMode: "auto" },
});
vm.runInNewContext(unchangedAssets.payload, unchangedAssets.context);
const unchangedPreviousState = unchangedAssets.window.__CODEX_DREAM_SKIN_STATE__;
vm.runInNewContext(unchangedAssets.payloadFor({
  id: "unchanged-assets-second-pass",
  appearance: "dark",
  art: { safeArea: "right", taskMode: "ambient" },
}), unchangedAssets.context);
assert.deepEqual(unchangedAssets.createdUrls, ["blob:fixture-1"], "Reinjection must reuse unchanged artwork Blob URLs.");
assert.deepEqual(unchangedAssets.revokedUrls, [], "Reused artwork must stay live until the current theme is cleaned up.");
assert.equal(unchangedPreviousState.cleanup(), false);
assert.equal(unchangedAssets.window.__CODEX_DREAM_SKIN_STATE__.cleanup(), true);
assert.deepEqual(unchangedAssets.revokedUrls, ["blob:fixture-1"]);

const invalidAssets = createFixture({ id: "invalid-assets" });
assert.throws(() => vm.runInNewContext(invalidAssets.payloadFor(
  { id: "invalid-assets" },
  ".invalid {}",
  {
    assets: { valid: "data:image/png;base64,AA==", invalid: "not-a-data-url" },
    roles: { homeHero: "valid", homeBackground: "valid", taskBackground: "invalid" },
  },
), invalidAssets.context), /artwork payload is invalid/);
assert.deepEqual(invalidAssets.createdUrls, ["blob:fixture-1"]);
assert.deepEqual(invalidAssets.revokedUrls, ["blob:fixture-1"], "A partial payload failure must release newly-created Blobs.");
assert.equal(invalidAssets.window.__CODEX_DREAM_SKIN_STATE__, undefined);

const routePassesBeforeResize = defaultMetrics.routePasses;
const rootPassesBeforeResize = defaultMetrics.rootPasses;
const attributeWritesBeforeResize = defaultMetrics.attributeWrites;
defaults.observers[0].callback([]);
assert.equal(defaults.timers.size, 1, "The fixture should begin with one pending mutation pass.");
for (let index = 0; index < 50; index += 1) {
  defaults.dispatchWindowEvent("resize");
  defaults.observers[0].callback([]);
}
defaults.observers[1].callback([{ attributeName: "class" }]);
assert.equal(defaults.attributes.get("data-dream-resizing"), "true");
assert.equal(defaultMetrics.routePasses, routePassesBeforeResize, "Resize bursts must not rescan routes while dragging.");
assert.equal(defaultMetrics.rootPasses, rootPassesBeforeResize, "Resize bursts must not recompute root theme state.");
assert.equal(defaultMetrics.layoutReads, 0, "Resize bursts must not force layout reads.");
assert.equal(defaultMetrics.attributeWrites, attributeWritesBeforeResize + 1,
  "Resize bursts must write the resizing attribute only once while dragging.");
assert.equal(defaults.timers.size, 1, "Resize bursts should retain one trailing timer.");
defaults.flushTimers(179);
assert.equal(defaultMetrics.routePasses, routePassesBeforeResize, "The route pass must wait for the resize debounce.");
assert.equal(defaults.attributes.get("data-dream-resizing"), "true");
defaults.flushTimers(180);
assert.equal(defaultMetrics.routePasses, routePassesBeforeResize + 1, "Resize completion should rescan routes exactly once.");
assert.equal(defaultMetrics.rootPasses, rootPassesBeforeResize + 1, "Resize completion should restore root theme state once.");
assert.equal(defaultMetrics.layoutReads, 0, "Resize completion must not read layout geometry.");
assert.equal(defaults.attributes.has("data-dream-resizing"), false);

// Auto appearance must continue following the native shell after the skin is
// already installed. The fixture makes the injected root color-scheme win
// whenever our class remains on <html>, so a temporary native probe is needed
// for each light → dark → light transition.
const shellFollow = createFixture({
  id: "shell-follow",
  appearance: "auto",
  art: { safeArea: "auto", taskMode: "auto" },
});
shellFollow.root.className = "";
vm.runInNewContext(shellFollow.payload, shellFollow.context);
assert.equal(shellFollow.attributes.get("data-dream-shell"), "light");
shellFollow.setNativeShell("dark");
shellFollow.window.__CODEX_DREAM_SKIN_STATE__.ensure();
assert.equal(shellFollow.attributes.get("data-dream-shell"), "dark");
shellFollow.setNativeShell("light");
shellFollow.window.__CODEX_DREAM_SKIN_STATE__.ensure();
assert.equal(shellFollow.attributes.get("data-dream-shell"), "light");

defaults.root.className = "";
defaults.body.setAttribute("data-theme", "dark");
defaults.observers[1].callback([{ type: "attributes", target: defaults.body }]);
defaults.flushTimers(64);
assert.equal(defaults.attributes.get("data-dream-shell"), "dark", "Body theme changes must apply without the fallback interval.");

const synchronousWide = createFixture({
  id: "synchronous-wide",
  appearance: "auto",
  art: { safeArea: "auto", taskMode: "auto" },
  artKey: "wide-art",
  artMetadata: {
    width: 2400,
    height: 1350,
    ratio: 2400 / 1350,
    wide: true,
    aspect: "wide",
    taskMode: "ambient",
  },
});
vm.runInNewContext(synchronousWide.payload, synchronousWide.context);
assert.equal(synchronousWide.attributes.get("data-dream-art-wide"), "true");
assert.equal(synchronousWide.attributes.get("data-dream-art-aspect"), "wide");
assert.equal(synchronousWide.attributes.get("data-dream-home-background-wide"), "true");
assert.equal(synchronousWide.attributes.get("data-dream-task-background-wide"), "true");
assert.equal(synchronousWide.attributes.get("data-dream-art-task-mode"), "ambient");
assert.equal(synchronousWide.attributes.get("data-dream-art-ready"), "false");

const cachedAnalysis = {
  width: 2400,
  height: 1350,
  ratio: 2400 / 1350,
  wide: true,
  aspect: "wide",
  taskMode: "ambient",
  safeArea: "left",
  focusX: 0.72,
  focusY: 0.48,
  accentRgb: { r: 180, g: 90, b: 110 },
};
const cached = createFixture({
  id: "cached-wide",
  appearance: "auto",
  art: { safeArea: "auto", taskMode: "auto" },
  artKey: "cached-art",
  artMetadata: synchronousWide.window.__CODEX_DREAM_SKIN_STATE__.artMetadata,
}, { analysisCache: new Map([["cached-art", cachedAnalysis]]) });
vm.runInNewContext(cached.payload, cached.context);
assert.equal(cached.attributes.get("data-dream-art-ready"), "true");
assert.equal(cached.attributes.get("data-dream-art-safe-area"), "left");
assert.equal(cached.window.__CODEX_DREAM_SKIN_STATE__.metrics.analysisCacheHits, 1);
assert.equal(cached.window.__CODEX_DREAM_SKIN_STATE__.metrics.analysisRuns, 0);

const previousWideState = synchronousWide.window.__CODEX_DREAM_SKIN_STATE__;
const stableStyle = synchronousWide.nodes.get("codex-dream-skin-style");
synchronousWide.dispatchWindowEvent("resize");
const previousResizeTimeout = previousWideState.resizeTimeout;
assert.equal(synchronousWide.attributes.get("data-dream-resizing"), "true");
assert.ok(synchronousWide.timers.has(previousResizeTimeout));
vm.runInNewContext(synchronousWide.payloadFor({
  id: "switched-wide",
  appearance: "dark",
  art: { safeArea: "right", taskMode: "ambient" },
  artKey: "switched-art",
  artMetadata: {
    width: 2400,
    height: 1350,
    ratio: 2400 / 1350,
    wide: true,
    aspect: "wide",
    taskMode: "ambient",
  },
}, ".fixture { color: red; }"), synchronousWide.context);
assert.equal(synchronousWide.nodes.get("codex-dream-skin-style"), stableStyle);
assert.equal(stableStyle.textContent, ".fixture { color: red; }");
assert.equal(stableStyle.dataset.dreamSkinVersion, "test");
assert.equal(synchronousWide.rootStyle.values.get("--dream-skin-art"), 'url("blob:fixture-1")');
assert.deepEqual(synchronousWide.createdUrls, ["blob:fixture-1"]);
assert.deepEqual(synchronousWide.revokedUrls, []);
assert.equal(synchronousWide.attributes.has("data-dream-resizing"), false, "Theme reinjection must clear resize state.");
assert.equal(synchronousWide.timers.has(previousResizeTimeout), false, "Theme reinjection must cancel the old resize timer.");
assert.equal(synchronousWide.windowListeners.get("resize")?.size, 1, "Theme reinjection must replace its resize listener.");
assert.equal(previousWideState.cleanup(), false, "An old async cleanup must not remove the new theme.");

const brightPixels = new Uint8ClampedArray(96 * 32 * 4);
for (let offset = 0; offset < brightPixels.length; offset += 4) {
  brightPixels[offset] = 245;
  brightPixels[offset + 1] = 224;
  brightPixels[offset + 2] = 224;
  brightPixels[offset + 3] = 255;
}
const nativeDark = createFixture({
  id: "native-dark-contract",
  appearance: "auto",
  art: { safeArea: "auto", taskMode: "auto" },
}, {
  nativeShell: "dark",
  analysisFixture: { naturalWidth: 2400, naturalHeight: 800, pixels: brightPixels },
});
vm.runInNewContext(nativeDark.payload, nativeDark.context);
await Promise.resolve();
await Promise.resolve();
nativeDark.window.__CODEX_DREAM_SKIN_STATE__.ensure();
assert.equal(nativeDark.window.__CODEX_DREAM_SKIN_STATE__.analysis.shell, "light");
assert.equal(nativeDark.attributes.get("data-dream-shell"), "dark");
assert.match(nativeDark.rootStyle.values.get("--ds-bg"), /^#[0-9a-f]{6}$/);
assert.ok(Number.parseInt(nativeDark.rootStyle.values.get("--ds-bg").slice(1), 16) < 0x303030);

const explicit = createFixture({
  id: "explicit-contract",
  appearance: "dark",
  art: { focusX: 0.15, focusY: 0.8, safeArea: "none", taskMode: "off" },
});
const explicitResult = vm.runInNewContext(explicit.payload, explicit.context);
assert.equal(explicitResult.shell, "dark");
assert.equal(explicit.attributes.get("data-dream-shell"), "dark");
assert.equal(explicit.attributes.get("data-dream-art-safe-area"), "none");
assert.equal(explicit.attributes.get("data-dream-art-safe"), "none");
assert.equal(explicit.attributes.get("data-dream-art-task-mode"), "off");
assert.equal(explicit.attributes.get("data-dream-task-mode"), "off");
assert.equal(explicit.attributes.get("data-dream-artwork-layout"), "legacy");
assert.equal(explicit.rootStyle.values.get("--dream-art-position"), "15.00% 80.00%");
assert.equal(explicit.window.__CODEX_DREAM_SKIN_STATE__.analysis, null);

const banner = createFixture({
  id: "banner-contract",
  appearance: "auto",
  art: { safeArea: "left", taskMode: "banner" },
  artMetadata: {
    width: 2560,
    height: 1440,
    ratio: 2560 / 1440,
    wide: true,
    aspect: "ultrawide",
    taskMode: "banner",
    safeArea: "left",
    focusX: 0.72,
    focusY: 0.44,
  },
});
vm.runInNewContext(banner.payload, banner.context);
assert.equal(banner.attributes.get("data-dream-art-wide"), "true");
assert.equal(banner.attributes.get("data-dream-art-task-mode"), "banner");
assert.equal(banner.attributes.get("data-dream-task-mode"), "banner");

explicit.dispatchWindowEvent("resize");
const explicitState = explicit.window.__CODEX_DREAM_SKIN_STATE__;
const explicitResizeTimeout = explicitState.resizeTimeout;
const explicitRoutePasses = explicitState.metrics.routePasses;
assert.equal(explicit.attributes.get("data-dream-resizing"), "true");
assert.ok(explicit.timers.has(explicitResizeTimeout));
assert.equal(explicit.window.__CODEX_DREAM_SKIN_STATE__.cleanup(), true);
assert.equal(explicit.root.classList.contains("codex-dream-skin"), false);
assert.equal(explicit.attributes.has("data-dream-shell"), false);
assert.equal(explicit.attributes.has("data-dream-art-safe-area"), false);
assert.equal(explicit.attributes.has("data-dream-art-task-mode"), false);
assert.equal(explicit.rootStyle.values.has("--dream-art-position"), false);
assert.equal(explicit.attributes.has("data-dream-resizing"), false, "Cleanup must clear resize state.");
assert.equal(explicit.timers.has(explicitResizeTimeout), false, "Cleanup must cancel the trailing resize timer.");
assert.equal(explicit.windowListeners.get("resize")?.size, 0, "Cleanup must remove its resize listener.");
explicit.flushTimers(180);
assert.equal(explicitState.metrics.routePasses, explicitRoutePasses, "Cleanup must prevent a delayed route pass.");
assert.equal(explicit.nodes.has("codex-dream-skin-style"), false);
assert.equal(explicit.nodes.has("codex-dream-skin-chrome"), false);
assert.deepEqual(explicit.revokedUrls, ["blob:fixture-1"]);
await Promise.resolve();
await Promise.resolve();
assert.equal(explicit.root.classList.contains("codex-dream-skin"), false);
assert.equal(explicit.nodes.has("codex-dream-skin-style"), false);
assert.equal(explicit.window.__CODEX_DREAM_SKIN_STATE__, undefined);

console.log("PASS: renderer honors adaptive art metadata, fallback, and cleanup behavior.");
