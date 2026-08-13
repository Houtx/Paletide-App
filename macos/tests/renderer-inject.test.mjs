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
for (const [variable, selector] of [
  ["--dream-skin-suggestion-cards-art", /group\\\/home-suggestions button/],
  ["--dream-skin-composer-art", /composer-surface-chrome/],
  ["--dream-skin-sidebar-art", /aside\.app-shell-left-panel/],
]) {
  assert.ok(css.includes(`background-image: var(${variable}, none) !important;`),
    `${variable} must drive a native container background.`);
  assert.match(css, selector, `${variable} must remain scoped to its native container.`);
}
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
  /data-dream-resizing="true"\]\s*\{[\s\S]{0,300}--dream-skin-home-hero-art:\s*none !important;[\s\S]{0,400}--dream-skin-sidebar-art:\s*none !important;/,
  "Live resizing must suspend all large artwork until the trailing resize pass.",
);
assert.match(
  css,
  /data-dream-effects="true"[\s\S]{0,2400}--ds-home-hero-art-brightness[\s\S]{0,120}--ds-home-hero-art-saturation/s,
  "Theme Studio artwork filters must remain opt-in and variable driven.",
);
assert.match(
  css,
  /data-dream-glow="soft"[\s\S]{0,600}\.composer-surface-chrome:focus-within/s,
  "Theme glow must provide a keyboard-safe composer focus treatment.",
);
assert.match(
  css,
  /#codex-dream-skin-effects\.dream-skin-effects\s*\{[^}]*contain:\s*strict;[^}]*pointer-events:\s*none;/s,
  "The dynamic home decoration must be isolated and unable to intercept input.",
);
const starAnimationStart = css.indexOf("@keyframes dream-skin-star-drift");
const starAnimationEnd = css.indexOf("\n}\n", starAnimationStart) + 3;
assert.ok(starAnimationStart >= 0 && starAnimationEnd > starAnimationStart,
  "The dynamic star animation must remain present.");
const starAnimation = css.slice(starAnimationStart, starAnimationEnd);
assert.match(starAnimation, /transform:/);
assert.match(starAnimation, /opacity:/);
assert.doesNotMatch(starAnimation, /(?:top|left|filter|background|box-shadow)\s*:/,
  "Dynamic stars may animate only transform and opacity.");
assert.match(
  css,
  /data-dream-effects-paused="true"[\s\S]{0,240}#codex-dream-skin-effects[\s\S]{0,160}display:\s*none !important;/,
  "Paused effects must hide the continuous decoration layer.",
);
assert.match(
  css,
  /@media \(prefers-reduced-motion: reduce\)[\s\S]{0,420}#codex-dream-skin-effects\s*\{\s*display:\s*none !important;/,
  "Reduced Motion must disable the dynamic decoration layer.",
);
assert.doesNotMatch(
  template,
  /(?:setInterval|setTimeout)\([^)]*(?:star|particle|effect)/i,
  "Theme effects must not add a JavaScript animation timer.",
);
assert.match(
  template,
  /THEME\.schemaVersion === 2 && THEME\.kind === "composition"/,
  "Designer rendering must require the explicit schemaVersion 2 composition contract.",
);
assert.match(
  template,
  /if \(!normalizedEffects \|\| normalizedComposition\) return;/,
  "Baked composition artwork must bypass the v1 effect stack at runtime.",
);
assert.match(
  css,
  /data-dream-composition="true"\]\[data-dream-route="home"\][\s\S]{0,180}main\.main-surface\.dream-skin-home-shell\s*\{[\s\S]{0,500}background-image:\s*var\(--dream-skin-home-background-art,/,
  "Composition home artwork must be painted in the same main content space as the editor preview.",
);
assert.match(
  css,
  /data-dream-composition="true"\]\[data-dream-route="home"\][\s\S]{0,260}dream-skin-home > div:first-child > div:first-child > div:first-child::before,[\s\S]{0,360}content:\s*none !important;[\s\S]{0,220}filter:\s*none !important;/,
  "Composition home heroes must remove the legacy readability scrim instead of dimming baked artwork.",
);
assert.match(
  css,
  /data-dream-composition="true"\]\[data-dream-route="task"\][\s\S]{0,160}main\.main-surface:not\(\.dream-skin-home-shell\)::before\s*\{[\s\S]{0,720}transform:\s*none !important;[\s\S]{0,280}opacity:\s*1 !important;/,
  "Composition task artwork must not receive a second crop or dimming pass.",
);
assert.match(
  css,
  /data-dream-composition="true"\]\[data-dream-route="task"\][\s\S]{0,160}main\.main-surface:not\(\.dream-skin-home-shell\)::before\s*\{[\s\S]{0,720}background-blend-mode:\s*normal !important;[\s\S]{0,320}filter:\s*none !important;[\s\S]{0,320}opacity:\s*1 !important;/,
  "Composition task artwork must retain only its baked image treatment on every task route.",
);
assert.match(
  css,
  /data-dream-composition="true"\]\[data-dream-route="task"\][\s\S]{0,160}main\.main-surface:not\(\.dream-skin-home-shell\)::after\s*\{[\s\S]{0,260}content:\s*none !important;[\s\S]{0,220}filter:\s*none !important;/,
  "Composition task artwork must not retain the legacy task readability overlay.",
);
assert.match(
  css,
  /data-dream-composition="true"\]:not\([\s\S]{0,160}data-dream-composition-task-background-hidden="true"[\s\S]{0,260}data-dream-task-mode="off"[\s\S]{0,320}main\.main-surface:not\(\.dream-skin-home-shell\)::before,[\s\S]{0,760}content:\s*none !important;/,
  "Only legacy compositions must hide their whole baked task image for taskMode off.",
);
for (const selector of [
  /not\(\[data-dream-composition="true"\]\):is\(\[data-dream-task-mode="off"\]/,
  /not\(\[data-dream-composition="true"\]\):is\(\[data-dream-task-mode="ambient"\][\s\S]{0,240}div\.sticky:has\(input\[type="text"\]\)/,
]) {
  assert.match(css, selector,
    "Legacy task-route presentation branches must not override a composition's baked artwork.");
}
for (const [variable, selector] of [
  ["--dream-skin-composer-art", /data-dream-composition="true"\][\s\S]{0,180}\.composer-surface-chrome/],
  ["--dream-skin-sidebar-art", /data-dream-composition="true"\][\s\S]{0,180}aside\.app-shell-left-panel/],
]) {
  assert.match(css, selector, `${variable} must remain available to a composition on every route.`);
}
assert.match(
  template,
  /normalizedPayload\?\.variants[\s\S]{0,1400}payloadVariant\.roles[\s\S]{0,1000}payloadVariant\.decorations/,
  "The renderer must consume variant artwork and decoration asset mappings.",
);
assert.match(
  template,
  /window\.innerWidth < COMPOSITION_BREAKPOINT \? "compact" : "wide"/,
  "Composition variants must switch at the fixed 900px viewport breakpoint.",
);
assert.doesNotMatch(
  template,
  /(?:getBoundingClientRect|offsetWidth|offsetHeight|clientWidth|clientHeight)\s*[;(]/,
  "Composition reconciliation must not measure native DOM geometry.",
);
for (const variable of [
  "--ds-composition-hero-height",
  "--ds-composition-content-width",
  "--ds-composition-outer-margin",
  "--ds-composition-card-gap",
  "--ds-composition-card-overlap",
]) {
  assert.match(css, new RegExp(variable), `Designer CSS must consume ${variable}.`);
}
assert.match(
  css,
  /\.dream-skin-composition-decoration\s*\{[^}]*pointer-events:\s*none;[^}]*opacity:\s*var\(--ds-decoration-opacity/s,
  "Designer decorations must be visual-only and unable to intercept native controls.",
);
for (const animationName of ["dream-skin-decoration-float", "dream-skin-decoration-pulse"]) {
  const start = css.indexOf(`@keyframes ${animationName}`);
  const end = css.indexOf("\n}\n", start) + 3;
  assert.ok(start >= 0 && end > start, `${animationName} must be present.`);
  const animation = css.slice(start, end);
  assert.match(animation, /transform:/);
  assert.match(animation, /opacity:/);
  assert.doesNotMatch(animation, /(?:top|right|bottom|left|filter|background|box-shadow)\s*:/,
    `${animationName} may animate only transform and opacity.`);
}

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
  homeRoute = false,
  reducedMotion = false,
  hidden = false,
  viewportWidth = 1200,
  headerAnchor = true,
  composerAnchor = true,
} = {}) {
  let fixtureShell = nativeShell;
  let fixtureHomeRoute = homeRoute;
  let fixtureReducedMotion = reducedMotion;
  let fixtureViewportWidth = viewportWidth;
  const nodes = new Map();
  const attributes = new Map();
  const bodyAttributes = new Map();
  const observers = [];
  const timers = new Map();
  const windowListeners = new Map();
  const documentListeners = new Map();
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
  const home = {
    classList: createClassList(),
    querySelector() { return null; },
    querySelectorAll() { return []; },
  };
  const homeIndicator = {
    closest(selector) { return selector === '[role="main"]' ? home : null; },
  };
  let header = null;
  let composer = null;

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
    const elementAttributes = new Map();
    const element = {
      id: "",
      dataset: {},
      style: createStyleDeclaration(),
      classList: createClassList(),
      parentElement: null,
      src: "",
      textContent: "",
      innerHTML: "",
      children: [],
      appendChild(node) {
        node.parentElement = element;
        element.children.push(node);
        if (node.id) nodes.set(node.id, node);
      },
      getAttribute(name) { return elementAttributes.get(name) ?? null; },
      setAttribute(name, value) { elementAttributes.set(name, String(value)); },
      querySelector(selector) {
        if (!childNodes.has(selector)) childNodes.set(selector, { textContent: "" });
        return childNodes.get(selector);
      },
      remove() {
        if (element.id) nodes.delete(element.id);
        if (Array.isArray(element.parentElement?.children)) {
          element.parentElement.children = element.parentElement.children.filter((child) => child !== element);
        }
        element.parentElement = null;
      },
    };
    return element;
  };
  if (headerAnchor) {
    header = createElement("header");
    header.classList.add("app-header-tint");
    header.parentElement = shellMain;
  }
  if (composerAnchor) {
    composer = createElement("div");
    composer.classList.add("composer-surface-chrome");
    composer.parentElement = home;
  }

  const document = {
    documentElement: root,
    head: root,
    body,
    hidden,
    createElement,
    getElementById(id) { return nodes.get(id) ?? null; },
    querySelector(selector) {
      if (selector === "main.main-surface" || selector === "main") return shellMain;
      if (selector === '[data-testid="home-icon"]') return fixtureHomeRoute ? homeIndicator : null;
      if (selector === "main.main-surface > header.app-header-tint") {
        return fixtureHomeRoute ? header : null;
      }
      if (selector === ".composer-surface-chrome") return fixtureHomeRoute ? composer : null;
      return null;
    },
    querySelectorAll(selector) {
      if (selector === '[role="main"]') return fixtureHomeRoute ? [home] : [];
      if (selector === '[role="main"].dream-skin-home') {
        return home.classList.contains("dream-skin-home") ? [home] : [];
      }
      if (selector === ".dream-skin-home") return home.classList.contains("dream-skin-home") ? [home] : [];
      return [];
    },
    addEventListener(name, handler) {
      if (!documentListeners.has(name)) documentListeners.set(name, new Set());
      documentListeners.get(name).add(handler);
    },
    removeEventListener(name, handler) { documentListeners.get(name)?.delete(handler); },
  };
  const createMediaQuery = (matches) => ({
    matches,
    listeners: new Set(),
    addEventListener(name, handler) { if (name === "change") this.listeners.add(handler); },
    removeEventListener(name, handler) { if (name === "change") this.listeners.delete(handler); },
    dispatch() { for (const handler of this.listeners) handler({ matches: this.matches }); },
  });
  const colorMediaQuery = createMediaQuery(false);
  const motionMediaQuery = createMediaQuery(reducedMotion);
  const mediaQueries = {
    color: colorMediaQuery,
    motion: motionMediaQuery,
  };
  const revokedUrls = [];
  const createdUrls = [];
  const window = {
    get innerWidth() { return fixtureViewportWidth; },
    addEventListener(name, handler) {
      if (!windowListeners.has(name)) windowListeners.set(name, new Set());
      windowListeners.get(name).add(handler);
    },
    removeEventListener(name, handler) { windowListeners.get(name)?.delete(handler); },
    matchMedia(query) {
      if (query === "(prefers-reduced-motion: reduce)") {
        motionMediaQuery.matches = fixtureReducedMotion;
        return motionMediaQuery;
      }
      colorMediaQuery.matches = fixtureShell === "dark";
      return colorMediaQuery;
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
    document,
    documentListeners,
    header,
    composer,
    flushTimers,
    nodes,
    observers,
    payload: payloadFor(theme),
    payloadFor,
    revokedUrls,
    root,
    rootStyle,
    timers,
    mediaQueries,
    window,
    dispatchWindowEvent(name) {
      for (const handler of windowListeners.get(name) ?? []) handler();
    },
    windowListeners,
    setNativeShell(value) { fixtureShell = value; },
    setHomeRoute(value) { fixtureHomeRoute = value; },
    setViewportWidth(value) { fixtureViewportWidth = value; },
    setHidden(value) {
      document.hidden = value;
      for (const handler of documentListeners.get("visibilitychange") ?? []) handler();
    },
    setReducedMotion(value) {
      fixtureReducedMotion = value;
      motionMediaQuery.matches = value;
      motionMediaQuery.dispatch();
    },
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
assert.equal(defaults.attributes.has("data-dream-effects"), false,
  "Legacy themes must not opt into Theme Studio rendering.");
assert.equal(defaults.nodes.has("codex-dream-skin-effects"), false,
  "Legacy themes must not create a decoration layer.");
assert.equal(defaults.rootStyle.values.has("--ds-surface-opacity"), false,
  "Legacy themes must not receive effect variables.");
assert.equal(defaults.attributes.has("data-dream-composition"), false,
  "SchemaVersion 1 themes must not opt into designer rendering.");
assert.equal(defaults.rootStyle.values.has("--ds-composition-hero-height"), false,
  "SchemaVersion 1 themes must not receive designer layout variables.");
assert.equal(defaults.nodes.has("codex-dream-skin-home-header-badge"), false);
assert.equal(defaults.nodes.has("codex-dream-skin-composer-corner-decal"), false);

const effectsTheme = {
  id: "effects-contract",
  appearance: "dark",
  artworkLayout: "layered",
  art: { safeArea: "center", taskMode: "ambient" },
  artworks: {
    homeHero: {
      image: "hero.png",
      effects: { opacity: 0.58, brightness: 1.18, saturation: 1.42, blur: 3, scrim: 0.22 },
    },
    homeBackground: { image: "home.png" },
    taskBackground: {
      image: "task.png",
      effects: { opacity: 0.76, scrim: 0.31 },
    },
  },
  effects: {
    artwork: { opacity: 0.91, brightness: 0.94, saturation: 1.08, blur: 1, scrim: 0.12 },
    surface: {
      material: "crystal", opacity: 0.66, blur: 24, border: 0.73, cornerRadius: 17, shadow: 0.64,
    },
    glow: { mode: "vivid", intensity: 0.82 },
    motion: { mode: "dynamic", intensity: 0.62 },
  },
};
const effectsFixture = createFixture(effectsTheme, { homeRoute: true });
vm.runInNewContext(effectsFixture.payload, effectsFixture.context);
assert.equal(effectsFixture.attributes.get("data-dream-effects"), "true");
assert.equal(effectsFixture.attributes.get("data-dream-surface-material"), "crystal");
assert.equal(effectsFixture.attributes.get("data-dream-glow"), "vivid");
assert.equal(effectsFixture.attributes.get("data-dream-motion"), "dynamic");
assert.equal(effectsFixture.attributes.get("data-dream-route"), "home");
assert.equal(effectsFixture.attributes.get("data-dream-effects-paused"), "false");
assert.equal(effectsFixture.rootStyle.values.get("--ds-surface-opacity"), "0.66");
assert.equal(effectsFixture.rootStyle.values.get("--ds-surface-blur"), "24px");
assert.equal(effectsFixture.rootStyle.values.get("--ds-surface-radius"), "17px");
assert.equal(effectsFixture.rootStyle.values.get("--ds-glow-intensity"), "0.82");
assert.equal(effectsFixture.rootStyle.values.get("--ds-motion-intensity"), "0.62");
assert.equal(effectsFixture.rootStyle.values.get("--ds-home-hero-art-opacity"), "0.58");
assert.equal(effectsFixture.rootStyle.values.get("--ds-home-hero-art-brightness"), "1.18");
assert.equal(effectsFixture.rootStyle.values.get("--ds-home-background-art-opacity"), "0.91");
assert.equal(effectsFixture.rootStyle.values.get("--ds-task-background-art-opacity"), "0.76");
assert.equal(effectsFixture.rootStyle.values.get("--ds-task-background-art-brightness"), "0.94");
const effectLayer = effectsFixture.nodes.get("codex-dream-skin-effects");
assert.ok(effectLayer, "A dynamic home theme must create its decoration layer.");
assert.equal(effectLayer.getAttribute("aria-hidden"), "true");
assert.equal(effectLayer.getAttribute("role"), "presentation");
assert.equal(effectLayer.children.length, 8, "The decoration layer must contain exactly eight stars.");
effectsFixture.window.__CODEX_DREAM_SKIN_STATE__.ensure();
assert.equal(effectsFixture.nodes.get("codex-dream-skin-effects"), effectLayer,
  "Repeated reconciliation must reuse the one decoration layer.");

const zeroIntensityFixture = createFixture({
  ...effectsTheme,
  id: "effects-zero-intensity",
  effects: {
    ...effectsTheme.effects,
    glow: { mode: "vivid", intensity: 0 },
    motion: { mode: "dynamic", intensity: 0 },
  },
}, { homeRoute: true });
vm.runInNewContext(zeroIntensityFixture.payload, zeroIntensityFixture.context);
assert.equal(zeroIntensityFixture.attributes.get("data-dream-glow"), "off",
  "Zero glow intensity must be equivalent to disabling glow.");
assert.equal(zeroIntensityFixture.attributes.get("data-dream-motion"), "off",
  "Zero motion intensity must be equivalent to disabling motion.");
assert.equal(zeroIntensityFixture.nodes.has("codex-dream-skin-effects"), false,
  "Zero motion intensity must not create a continuous decoration layer.");
assert.equal(zeroIntensityFixture.window.__CODEX_DREAM_SKIN_STATE__.cleanup(), true);

effectsFixture.dispatchWindowEvent("resize");
assert.equal(effectsFixture.attributes.get("data-dream-effects-paused"), "true");
effectsFixture.flushTimers(180);
assert.equal(effectsFixture.attributes.get("data-dream-effects-paused"), "false");
effectsFixture.setHidden(true);
assert.equal(effectsFixture.attributes.get("data-dream-effects-paused"), "true");
effectsFixture.setHidden(false);
assert.equal(effectsFixture.attributes.get("data-dream-effects-paused"), "false");
effectsFixture.setReducedMotion(true);
assert.equal(effectsFixture.attributes.get("data-dream-effects-paused"), "true");
effectsFixture.setReducedMotion(false);
assert.equal(effectsFixture.attributes.get("data-dream-effects-paused"), "false");

effectsFixture.setHomeRoute(false);
effectsFixture.window.__CODEX_DREAM_SKIN_STATE__.ensure({ root: false, route: true });
assert.equal(effectsFixture.attributes.get("data-dream-route"), "task");
assert.equal(effectsFixture.nodes.has("codex-dream-skin-effects"), false,
  "Task routes must remove continuous decoration.");
effectsFixture.setHomeRoute(true);
effectsFixture.window.__CODEX_DREAM_SKIN_STATE__.ensure({ root: false, route: true });
assert.equal(effectsFixture.nodes.get("codex-dream-skin-effects")?.children.length, 8);

vm.runInNewContext(effectsFixture.payloadFor({
  ...effectsTheme,
  id: "effects-hot-reapply",
  effects: {
    ...effectsTheme.effects,
    glow: { mode: "soft", intensity: 0.34 },
  },
}), effectsFixture.context);
assert.equal(effectsFixture.attributes.get("data-dream-glow"), "soft");
assert.equal(effectsFixture.rootStyle.values.get("--ds-glow-intensity"), "0.34");
assert.equal(effectsFixture.nodes.get("codex-dream-skin-effects")?.children.length, 8,
  "Hot reapply must leave one complete decoration layer.");
assert.equal(effectsFixture.documentListeners.get("visibilitychange")?.size, 1,
  "Hot reapply must replace its visibility listener.");

vm.runInNewContext(effectsFixture.payloadFor({
  id: "effects-to-legacy",
  appearance: "dark",
  art: { safeArea: "center", taskMode: "ambient" },
}), effectsFixture.context);
assert.equal(effectsFixture.attributes.has("data-dream-effects"), false,
  "Hot reapply to a legacy theme must remove effect attributes.");
assert.equal(effectsFixture.rootStyle.values.has("--ds-surface-opacity"), false,
  "Hot reapply to a legacy theme must remove effect variables.");
assert.equal(effectsFixture.nodes.has("codex-dream-skin-effects"), false,
  "Hot reapply to a legacy theme must remove the decoration layer.");
assert.equal(effectsFixture.documentListeners.get("visibilitychange")?.size, 0,
  "Hot reapply to a legacy theme must remove the effect visibility listener.");

const effectsState = effectsFixture.window.__CODEX_DREAM_SKIN_STATE__;
assert.equal(effectsState.cleanup(), true);
assert.equal(effectsFixture.attributes.has("data-dream-effects"), false);
assert.equal(effectsFixture.attributes.has("data-dream-effects-paused"), false);
assert.equal(effectsFixture.attributes.has("data-dream-route"), false);
assert.equal(effectsFixture.rootStyle.values.has("--ds-surface-opacity"), false);
assert.equal(effectsFixture.rootStyle.values.has("--ds-home-hero-art-opacity"), false);
assert.equal(effectsFixture.nodes.has("codex-dream-skin-effects"), false);
assert.equal(effectsFixture.documentListeners.get("visibilitychange")?.size, 0);

const compositionTheme = {
  schemaVersion: 2,
  kind: "composition",
  id: "composition-contract",
  appearance: "dark",
  art: { safeArea: "center", taskMode: "ambient" },
  artworks: {
    homeHero: { image: "fallback-hero.png" },
    homeBackground: { image: "fallback-home.png" },
    taskBackground: { image: "task.png" },
  },
  variants: {
    wide: {
      artworks: {
        homeHero: { image: "wide-hero.jpg", focusX: 0.68, focusY: 0.42 },
        homeBackground: { image: "wide-home.jpg" },
      },
      decorations: {
        homeHeaderBadge: { image: "wide-badge.png", opacity: 0.78, motion: "float" },
        composerCornerDecal: { image: "wide-decal.png", opacity: 0.64, motion: "pulse" },
      },
    },
    compact: {
      artworks: {
        homeHero: { image: "compact-hero.jpg", focusX: 0.44, focusY: 0.5 },
        homeBackground: { image: "compact-home.jpg" },
      },
      decorations: {
        homeHeaderBadge: { image: "compact-badge.png", opacity: 0.9, motion: "pulse" },
        composerCornerDecal: { image: "compact-decal.png", opacity: 0.52, motion: "off" },
      },
    },
  },
  components: {
    layout: { heroHeight: 486, contentWidth: 1280, outerMargin: 42, cardGap: 21, cardOverlap: 74 },
    homeHero: {
      surface: { material: "crystal", opacity: 0.7, blur: 22, border: 0.72, cornerRadius: 18, shadow: 0.8 },
      glow: { mode: "vivid", intensity: 0.86 },
    },
    suggestionCards: {
      surface: { material: "glass", opacity: 0.76, blur: 18, border: 0.6, cornerRadius: 16, shadow: 0.62 },
      glow: { mode: "soft", intensity: 0.58 },
    },
    composer: {
      surface: { material: "solid", opacity: 0.94, blur: 0, border: 0.54, cornerRadius: 14, shadow: 0.5 },
      glow: { mode: "vivid", intensity: 0.7 },
    },
    sidebar: {
      surface: { material: "crystal", opacity: 0.68, blur: 24, border: 0.44, cornerRadius: 12, shadow: 0.46 },
      glow: { mode: "off", intensity: 0 },
    },
  },
  composition: { template: "neonStage" },
};
const compositionPayload = {
  assets: {
    fallbackHero: "data:image/png;base64,AA==",
    fallbackHome: "data:image/png;base64,AQ==",
    task: "data:image/png;base64,Ag==",
    wideHero: "data:image/jpeg;base64,Aw==",
    wideHome: "data:image/jpeg;base64,BA==",
    wideBadge: "data:image/png;base64,BQ==",
    wideDecal: "data:image/png;base64,Bg==",
    compactHero: "data:image/jpeg;base64,Bw==",
    compactHome: "data:image/jpeg;base64,CA==",
    compactBadge: "data:image/png;base64,CQ==",
    compactDecal: "data:image/png;base64,Cg==",
    wideSuggestionCards: "data:image/jpeg;base64,Cw==",
    wideComposer: "data:image/jpeg;base64,DA==",
    wideSidebar: "data:image/jpeg;base64,DQ==",
    compactSuggestionCards: "data:image/jpeg;base64,Dg==",
    compactComposer: "data:image/jpeg;base64,Dw==",
    compactSidebar: "data:image/jpeg;base64,EA==",
  },
  roles: { homeHero: "fallbackHero", homeBackground: "fallbackHome", taskBackground: "task" },
  variants: {
    wide: {
      roles: {
        homeHero: "wideHero",
        homeBackground: "wideHome",
        suggestionCards: "wideSuggestionCards",
        composer: "wideComposer",
        sidebar: "wideSidebar",
      },
      decorations: { homeHeaderBadge: "wideBadge", composerCornerDecal: "wideDecal" },
    },
    compact: {
      roles: {
        homeHero: "compactHero",
        homeBackground: "compactHome",
        suggestionCards: "compactSuggestionCards",
        composer: "compactComposer",
        sidebar: "compactSidebar",
      },
      decorations: { homeHeaderBadge: "compactBadge", composerCornerDecal: "compactDecal" },
    },
  },
};
const composition = createFixture(compositionTheme, { homeRoute: true, viewportWidth: 1200 });
vm.runInNewContext(
  composition.payloadFor(compositionTheme, ".composition {}", compositionPayload),
  composition.context,
);
const compositionWithoutContainerPayload = structuredClone(compositionPayload);
for (const layout of ["wide", "compact"]) {
  delete compositionWithoutContainerPayload.variants[layout].roles.suggestionCards;
  delete compositionWithoutContainerPayload.variants[layout].roles.composer;
  delete compositionWithoutContainerPayload.variants[layout].roles.sidebar;
}
const compositionWithoutContainerArt = createFixture(
  compositionTheme,
  { homeRoute: true, viewportWidth: 1200 },
);
vm.runInNewContext(
  compositionWithoutContainerArt.payloadFor(
    compositionTheme,
    ".composition-without-containers {}",
    compositionWithoutContainerPayload,
  ),
  compositionWithoutContainerArt.context,
);
assert.equal(
  compositionWithoutContainerArt.rootStyle.values.has("--dream-skin-suggestion-cards-art"),
  false,
);
assert.equal(
  compositionWithoutContainerArt.rootStyle.values.has("--dream-skin-composer-art"),
  false,
);
assert.equal(
  compositionWithoutContainerArt.rootStyle.values.has("--dream-skin-sidebar-art"),
  false,
  "Optional container artwork must not fall back to an unrelated theme image.",
);
assert.equal(compositionWithoutContainerArt.window.__CODEX_DREAM_SKIN_STATE__.cleanup(), true);
assert.equal(composition.attributes.get("data-dream-composition"), "true");
assert.equal(composition.attributes.get("data-dream-composition-layout"), "wide");
assert.equal(composition.attributes.get("data-dream-route"), "home");
assert.equal(composition.window.__CODEX_DREAM_SKIN_STATE__.metrics.layoutReads, 0);
assert.equal(composition.attributes.get("data-dream-effects"), undefined,
  "Composition component styles must not accidentally opt into v1 global effects.");
assert.equal(composition.rootStyle.values.get("--ds-composition-hero-height"), "486px");
assert.equal(composition.rootStyle.values.get("--ds-composition-content-width"), "1280px");
assert.equal(composition.rootStyle.values.get("--ds-composition-outer-margin"), "42px");
assert.equal(composition.rootStyle.values.get("--ds-composition-card-gap"), "21px");
assert.equal(composition.rootStyle.values.get("--ds-composition-card-overlap"), "74px");
assert.equal(composition.attributes.get("data-dream-component-home-hero-material"), "crystal");
assert.equal(composition.attributes.get("data-dream-component-suggestion-cards-glow"), "soft");
assert.equal(composition.attributes.get("data-dream-component-composer-material"), "solid");
assert.equal(composition.rootStyle.values.get("--ds-home-hero-glow-intensity"), "0.86");
assert.equal(composition.rootStyle.values.get("--ds-composer-surface-opacity"), "0.94");
assert.equal(composition.rootStyle.values.get("--dream-skin-home-hero-art"), 'url("blob:fixture-4")');
assert.equal(composition.rootStyle.values.get("--dream-skin-home-background-art"), 'url("blob:fixture-5")');
assert.equal(composition.rootStyle.values.get("--dream-skin-task-background-art"), 'url("blob:fixture-3")');
assert.equal(composition.rootStyle.values.get("--dream-skin-suggestion-cards-art"), 'url("blob:fixture-12")');
assert.equal(composition.rootStyle.values.get("--dream-skin-composer-art"), 'url("blob:fixture-13")');
assert.equal(composition.rootStyle.values.get("--dream-skin-sidebar-art"), 'url("blob:fixture-14")');
const wideBadge = composition.nodes.get("codex-dream-skin-home-header-badge");
const wideDecal = composition.nodes.get("codex-dream-skin-composer-corner-decal");
assert.ok(wideBadge && wideDecal, "Both configured designer decorations must mount on the home route.");
assert.equal(wideBadge.parentElement, composition.header);
assert.equal(wideDecal.parentElement, composition.composer);
assert.equal(wideBadge.getAttribute("aria-hidden"), "true");
assert.equal(wideDecal.getAttribute("aria-hidden"), "true");
assert.equal(wideBadge.getAttribute("data-dream-decoration-motion"), "float");
assert.equal(wideDecal.getAttribute("data-dream-decoration-motion"), "pulse");
assert.equal(wideBadge.style.values.get("--ds-decoration-opacity"), "0.78");
assert.equal(wideDecal.style.values.get("--ds-decoration-opacity"), "0.64");
assert.equal(composition.attributes.get("data-dream-composition-degraded"), "false");
assert.equal(composition.attributes.has("data-dream-composition-task-background-hidden"), false,
  "Compositions without the new contract must keep legacy taskMode-off behavior.");
composition.window.__CODEX_DREAM_SKIN_STATE__.ensure();
assert.equal(composition.nodes.get("codex-dream-skin-home-header-badge"), wideBadge);
assert.equal(composition.nodes.get("codex-dream-skin-composer-corner-decal"), wideDecal,
  "Repeated reconciliation must keep exactly one node per designer slot.");

const hiddenTaskBackgroundCompositionTheme = {
  ...compositionTheme,
  id: "composition-hidden-task-background",
  art: { ...compositionTheme.art, taskMode: "off" },
  composition: { ...compositionTheme.composition, taskBackgroundHidden: true },
};
const hiddenTaskBackgroundComposition = createFixture(hiddenTaskBackgroundCompositionTheme, {
  homeRoute: false,
});
vm.runInNewContext(
  hiddenTaskBackgroundComposition.payloadFor(
    hiddenTaskBackgroundCompositionTheme,
    ".composition-hidden-task-background {}",
    compositionPayload,
  ),
  hiddenTaskBackgroundComposition.context,
);
assert.equal(
  hiddenTaskBackgroundComposition.attributes.get("data-dream-composition-task-background-hidden"),
  "true",
  "The explicit designer contract must keep the baked task decoration image mounted."
);
assert.equal(hiddenTaskBackgroundComposition.attributes.get("data-dream-art-task-mode"), "off");
assert.equal(hiddenTaskBackgroundComposition.window.__CODEX_DREAM_SKIN_STATE__.cleanup(), true);
assert.equal(
  hiddenTaskBackgroundComposition.attributes.has("data-dream-composition-task-background-hidden"),
  false,
  "Cleanup must remove the task-background visibility contract."
);

composition.setViewportWidth(899);
composition.dispatchWindowEvent("resize");
assert.equal(composition.attributes.get("data-dream-effects-paused"), "true");
composition.flushTimers(180);
assert.equal(composition.attributes.get("data-dream-composition-layout"), "compact");
assert.equal(composition.attributes.get("data-dream-effects-paused"), "false");
assert.equal(composition.rootStyle.values.get("--dream-skin-home-hero-art"), 'url("blob:fixture-8")');
assert.equal(composition.rootStyle.values.get("--dream-skin-home-background-art"), 'url("blob:fixture-9")');
assert.equal(composition.rootStyle.values.get("--dream-skin-suggestion-cards-art"), 'url("blob:fixture-15")');
assert.equal(composition.rootStyle.values.get("--dream-skin-composer-art"), 'url("blob:fixture-16")');
assert.equal(composition.rootStyle.values.get("--dream-skin-sidebar-art"), 'url("blob:fixture-17")');
assert.equal(wideBadge.src, "blob:fixture-10");
assert.equal(wideDecal.src, "blob:fixture-11");
assert.equal(wideBadge.getAttribute("data-dream-decoration-motion"), "pulse");
assert.equal(wideDecal.getAttribute("data-dream-decoration-motion"), "off");

composition.setViewportWidth(900);
composition.dispatchWindowEvent("resize");
composition.flushTimers(180);
assert.equal(composition.attributes.get("data-dream-composition-layout"), "wide",
  "The 900px boundary itself belongs to the wide layout.");
composition.setHidden(true);
assert.equal(composition.attributes.get("data-dream-effects-paused"), "true");
composition.setHidden(false);
composition.setReducedMotion(true);
assert.equal(composition.attributes.get("data-dream-effects-paused"), "true");
composition.setReducedMotion(false);
assert.equal(composition.attributes.get("data-dream-effects-paused"), "false");

composition.setHomeRoute(false);
composition.window.__CODEX_DREAM_SKIN_STATE__.ensure({ root: false, route: true });
assert.equal(composition.attributes.get("data-dream-route"), "task");
assert.equal(composition.nodes.has("codex-dream-skin-home-header-badge"), false);
assert.equal(composition.nodes.has("codex-dream-skin-composer-corner-decal"), false,
  "Task routes must remove both designer decorations.");
composition.setHomeRoute(true);
composition.window.__CODEX_DREAM_SKIN_STATE__.ensure({ root: false, route: true });
assert.ok(composition.nodes.get("codex-dream-skin-home-header-badge"));
assert.ok(composition.nodes.get("codex-dream-skin-composer-corner-decal"));

const missingCompositionAnchors = createFixture(compositionTheme, {
  homeRoute: true,
  headerAnchor: false,
  composerAnchor: false,
});
vm.runInNewContext(
  missingCompositionAnchors.payloadFor(compositionTheme, ".missing {}", compositionPayload),
  missingCompositionAnchors.context,
);
assert.equal(missingCompositionAnchors.attributes.get("data-dream-composition-degraded"), "true");
assert.deepEqual(
  [...missingCompositionAnchors.window.__CODEX_DREAM_SKIN_STATE__.compatibilityDegradations].sort(),
  ["composerCornerDecal", "homeHeaderBadge"],
  "Missing stable anchors must be reported as a compatibility degradation.",
);
assert.equal(missingCompositionAnchors.nodes.has("codex-dream-skin-home-header-badge"), false);
assert.equal(missingCompositionAnchors.nodes.has("codex-dream-skin-composer-corner-decal"), false);
assert.equal(missingCompositionAnchors.window.__CODEX_DREAM_SKIN_STATE__.cleanup(), true);

const clampedCompositionTheme = {
  ...compositionTheme,
  id: "composition-clamped-runtime",
  components: {
    ...compositionTheme.components,
    layout: { heroHeight: -1, contentWidth: 9000, outerMargin: 99, cardGap: 1, cardOverlap: 999 },
  },
};
const clampedComposition = createFixture(clampedCompositionTheme);
vm.runInNewContext(
  clampedComposition.payloadFor(clampedCompositionTheme, ".clamped {}", compositionPayload),
  clampedComposition.context,
);
assert.equal(clampedComposition.rootStyle.values.get("--ds-composition-hero-height"), "260px");
assert.equal(clampedComposition.rootStyle.values.get("--ds-composition-content-width"), "1320px");
assert.equal(clampedComposition.rootStyle.values.get("--ds-composition-outer-margin"), "48px");
assert.equal(clampedComposition.rootStyle.values.get("--ds-composition-card-gap"), "8px");
assert.equal(clampedComposition.rootStyle.values.get("--ds-composition-card-overlap"), "96px");
assert.equal(clampedComposition.window.__CODEX_DREAM_SKIN_STATE__.cleanup(), true);

const compositionMotionTheme = {
  ...compositionTheme,
  id: "composition-motion-contract",
  effects: {
    surface: { material: "glass", opacity: 0.72 },
    glow: { mode: "soft", intensity: 0.5 },
    motion: { mode: "dynamic", intensity: 0.9 },
  },
};
const compositionMotion = createFixture(compositionMotionTheme, { homeRoute: true });
vm.runInNewContext(
  compositionMotion.payloadFor(compositionMotionTheme, ".composition-motion {}", compositionPayload),
  compositionMotion.context,
);
assert.equal(compositionMotion.attributes.get("data-dream-effects"), undefined,
  "Designer themes must not reapply the v1 filter and motion stack over baked artwork.");
assert.equal(compositionMotion.attributes.get("data-dream-motion"), undefined,
  "Designer themes reserve continuous motion for their off/float/pulse decoration contract.");
assert.equal(compositionMotion.rootStyle.values.has("--ds-motion-intensity"), false);
assert.equal(compositionMotion.nodes.has("codex-dream-skin-effects"), false,
  "A v1 dynamic fallback must not add star particles to a designer composition.");
assert.equal(
  compositionMotion.nodes.get("codex-dream-skin-home-header-badge")
    ?.getAttribute("data-dream-decoration-motion"),
  "float",
  "Per-decoration motion must remain active when unsupported global motion is suppressed.",
);
assert.equal(compositionMotion.window.__CODEX_DREAM_SKIN_STATE__.cleanup(), true);

vm.runInNewContext(composition.payloadFor({
  schemaVersion: 1,
  id: "composition-to-standard",
  appearance: "dark",
  art: { safeArea: "center", taskMode: "ambient" },
}), composition.context);
assert.equal(composition.attributes.has("data-dream-composition"), false);
assert.equal(composition.attributes.has("data-dream-composition-layout"), false);
assert.equal(composition.rootStyle.values.has("--ds-composition-hero-height"), false);
assert.equal(composition.rootStyle.values.has("--dream-skin-suggestion-cards-art"), false);
assert.equal(composition.rootStyle.values.has("--dream-skin-composer-art"), false);
assert.equal(composition.rootStyle.values.has("--dream-skin-sidebar-art"), false);
assert.equal(composition.nodes.has("codex-dream-skin-home-header-badge"), false);
assert.equal(composition.nodes.has("codex-dream-skin-composer-corner-decal"), false);
assert.equal(composition.documentListeners.get("visibilitychange")?.size, 0);
assert.deepEqual(composition.revokedUrls.sort(), [
  "blob:fixture-10", "blob:fixture-11", "blob:fixture-2", "blob:fixture-3", "blob:fixture-4",
  "blob:fixture-5", "blob:fixture-6", "blob:fixture-7", "blob:fixture-8", "blob:fixture-9",
  "blob:fixture-12", "blob:fixture-13", "blob:fixture-14", "blob:fixture-15",
  "blob:fixture-16", "blob:fixture-17",
].sort(), "Hot reapply must release every designer-only object URL.");
assert.equal(composition.window.__CODEX_DREAM_SKIN_STATE__.cleanup(), true);
assert.ok(composition.revokedUrls.includes("blob:fixture-1"),
  "The reused fallback object URL must remain live until the replacement theme is cleaned up.");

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
