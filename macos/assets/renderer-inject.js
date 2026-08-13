((cssText, artworkPayload, themeConfig) => {
  const STATE_KEY = "__CODEX_DREAM_SKIN_STATE__";
  const DISABLED_KEY = "__CODEX_DREAM_SKIN_DISABLED__";
  const STYLE_ID = "codex-dream-skin-style";
  const CHROME_ID = "codex-dream-skin-chrome";
  const EFFECTS_ID = "codex-dream-skin-effects";
  const COMPOSITION_DECORATION_IDS = {
    homeHeaderBadge: "codex-dream-skin-home-header-badge",
    composerCornerDecal: "codex-dream-skin-composer-corner-decal",
  };
  const COMPOSITION_BREAKPOINT = 900;
  const SHELL_ATTR = "data-dream-shell";
  const RESIZING_ATTR = "data-dream-resizing";
  const ART_ATTRS = [
    "data-dream-art-wide", "data-dream-art-safe", "data-dream-task-mode",
    "data-dream-art-safe-area", "data-dream-art-task-mode", "data-dream-art-aspect",
    "data-dream-art-ready", "data-dream-artwork-layout",
    "data-dream-home-background-wide", "data-dream-home-background-aspect",
    "data-dream-task-background-wide", "data-dream-task-background-aspect",
  ];
  const EFFECT_ATTRS = [
    "data-dream-effects", "data-dream-surface-material", "data-dream-glow",
    "data-dream-motion", "data-dream-effects-paused", "data-dream-route",
  ];
  const COMPOSITION_ATTRS = [
    "data-dream-composition", "data-dream-composition-layout",
    "data-dream-composition-degraded", "data-dream-composition-task-background-hidden",
    "data-dream-component-home-hero-material", "data-dream-component-home-hero-glow",
    "data-dream-component-suggestion-cards-material", "data-dream-component-suggestion-cards-glow",
    "data-dream-component-composer-material", "data-dream-component-composer-glow",
    "data-dream-component-sidebar-material", "data-dream-component-sidebar-glow",
  ];
  const VERSION = __DREAM_SKIN_VERSION_JSON__;
  const STYLE_REVISION = __DREAM_SKIN_STYLE_REVISION_JSON__;
  const THEME = themeConfig && typeof themeConfig === "object" ? themeConfig : {};
  const ART = THEME.art && typeof THEME.art === "object" ? THEME.art : {};
  const ARTWORKS = THEME.artworks && typeof THEME.artworks === "object" ? THEME.artworks : {};
  const ART_METADATA = THEME.artMetadata && typeof THEME.artMetadata === "object"
    ? THEME.artMetadata : null;
  const ARTWORK_METADATA = THEME.artworkMetadata && typeof THEME.artworkMetadata === "object"
    ? THEME.artworkMetadata : {};
  const ARTWORK_KEYS = THEME.artworkKeys && typeof THEME.artworkKeys === "object"
    ? THEME.artworkKeys : {};
  const EFFECTS = THEME.effects && typeof THEME.effects === "object" && !Array.isArray(THEME.effects)
    ? THEME.effects : null;
  const IS_COMPOSITION = THEME.schemaVersion === 2 && THEME.kind === "composition";
  const COMPOSITION_TASK_BACKGROUND_HIDDEN = IS_COMPOSITION
    && THEME.composition?.taskBackgroundHidden === true;
  const ANALYSIS_CACHE_KEY = "__CODEX_DREAM_SKIN_ANALYSIS_CACHE__";
  const THEME_VARIABLES = [
    "--ds-bg", "--ds-panel", "--ds-panel-2", "--ds-green", "--ds-lime",
    "--ds-cyan", "--ds-purple", "--ds-text", "--ds-muted", "--ds-line",
    "--ds-bg-rgb", "--ds-panel-rgb", "--ds-panel-2-rgb", "--ds-accent-rgb",
    "--ds-accent-alt-rgb", "--ds-secondary-rgb", "--ds-highlight-rgb",
    "--ds-text-rgb", "--ds-muted-rgb", "--ds-line-rgb",
    "--dream-art-focus-x", "--dream-art-focus-y", "--dream-art-position",
    "--dream-skin-focus-x", "--dream-skin-focus-y", "--dream-skin-art-position",
    "--dream-skin-art", "--dream-skin-home-hero-art", "--dream-skin-home-background-art",
    "--dream-skin-task-background-art", "--dream-skin-suggestion-cards-art",
    "--dream-skin-composer-art", "--dream-skin-sidebar-art", "--ds-home-hero-position",
    "--ds-home-background-position", "--ds-task-background-position",
    "--ds-home-hero-zoom", "--ds-home-background-zoom", "--ds-task-background-zoom",
    "--ds-home-hero-size", "--ds-home-background-size", "--ds-task-background-size",
    "--ds-task-banner-clip-top", "--ds-task-banner-clip-bottom",
    "--dream-skin-name", "--dream-skin-tagline", "--dream-skin-project-prefix",
    "--dream-skin-project-label", "--ds-surface-opacity", "--ds-surface-blur",
    "--ds-surface-border", "--ds-surface-radius", "--ds-surface-shadow",
    "--ds-glow-intensity", "--ds-motion-intensity", "--ds-motion-duration",
    "--ds-home-hero-art-opacity", "--ds-home-hero-art-brightness",
    "--ds-home-hero-art-saturation", "--ds-home-hero-art-blur", "--ds-home-hero-art-scrim",
    "--ds-home-background-art-opacity", "--ds-home-background-art-brightness",
    "--ds-home-background-art-saturation", "--ds-home-background-art-blur",
    "--ds-home-background-art-scrim", "--ds-task-background-art-opacity",
    "--ds-task-background-art-brightness", "--ds-task-background-art-saturation",
    "--ds-task-background-art-blur", "--ds-task-background-art-scrim",
    "--ds-composition-hero-height", "--ds-composition-content-width",
    "--ds-composition-outer-margin", "--ds-composition-card-gap",
    "--ds-composition-card-overlap",
    "--ds-home-hero-surface-opacity", "--ds-home-hero-surface-blur",
    "--ds-home-hero-surface-border", "--ds-home-hero-surface-radius",
    "--ds-home-hero-surface-shadow", "--ds-home-hero-glow-intensity",
    "--ds-suggestion-cards-surface-opacity", "--ds-suggestion-cards-surface-blur",
    "--ds-suggestion-cards-surface-border", "--ds-suggestion-cards-surface-radius",
    "--ds-suggestion-cards-surface-shadow", "--ds-suggestion-cards-glow-intensity",
    "--ds-composer-surface-opacity", "--ds-composer-surface-blur",
    "--ds-composer-surface-border", "--ds-composer-surface-radius",
    "--ds-composer-surface-shadow", "--ds-composer-glow-intensity",
    "--ds-sidebar-surface-opacity", "--ds-sidebar-surface-blur",
    "--ds-sidebar-surface-border", "--ds-sidebar-surface-radius",
    "--ds-sidebar-surface-shadow", "--ds-sidebar-glow-intensity",
  ];
  const installToken = {};
  const existingAnalysisCache = window[ANALYSIS_CACHE_KEY];
  const analysisCache = existingAnalysisCache && typeof existingAnalysisCache.get === "function" &&
    typeof existingAnalysisCache.set === "function" ? existingAnalysisCache : new Map();
  window[ANALYSIS_CACHE_KEY] = analysisCache;
  const homeHeroKey = typeof ARTWORK_KEYS.homeHero === "string" ? ARTWORK_KEYS.homeHero : THEME.artKey;
  let artAnalysis = typeof homeHeroKey === "string" ? analysisCache.get(homeHeroKey) ?? null : null;
  let analysisTimer = null;
  let samplingNativeShell = false;
  let rootObserver = null;
  const now = () => typeof performance === "object" && typeof performance.now === "function"
    ? performance.now() : Date.now();
  const metrics = {
    ensureCalls: 0,
    rootPasses: 0,
    routePasses: 0,
    layoutReads: 0,
    attributeWrites: 0,
    styleWrites: 0,
    textWrites: 0,
    analysisRuns: 0,
    analysisCacheHits: artAnalysis ? 1 : 0,
    firstEnsureMs: null,
    analysisMs: null,
  };
  window[DISABLED_KEY] = false;

  const previous = window[STATE_KEY];
  const normalizedPayload = typeof artworkPayload === "string"
    ? { assets: { legacy: artworkPayload }, roles: {
      homeHero: "legacy", homeBackground: "legacy", taskBackground: "legacy",
    } }
    : artworkPayload;
  const assetUrls = {};
  const assetSignatures = {};
  const createdAssetUrls = new Set();
  const reusableUrls = new Map();
  for (const [key, signature] of Object.entries(previous?.assetSignatures || {})) {
    const url = previous?.assetUrls?.[key];
    if (typeof signature === "string" && typeof url === "string") {
      reusableUrls.set(signature, url);
    }
  }
  const signatureFor = (dataUrl) => {
    if (typeof dataUrl !== "string") throw new Error("Paletide artwork payload is invalid");
    let first = 2166136261;
    let second = 5381;
    for (let index = 0; index < dataUrl.length; index += 1) {
      const code = dataUrl.charCodeAt(index);
      first = Math.imul(first ^ code, 16777619);
      second = Math.imul(second, 33) ^ code;
    }
    return `${dataUrl.length}:${first >>> 0}:${second >>> 0}`;
  };
  const createArtUrl = (artDataUrl) => {
    const comma = typeof artDataUrl === "string" ? artDataUrl.indexOf(",") : -1;
    if (comma < 0) throw new Error("Paletide artwork payload is invalid");
    const mime = /^data:([^;,]+)/.exec(artDataUrl)?.[1] || "image/png";
    const binary = atob(artDataUrl.slice(comma + 1));
    const bytes = new Uint8Array(binary.length);
    for (let index = 0; index < binary.length; index += 1) bytes[index] = binary.charCodeAt(index);
    return URL.createObjectURL(new Blob([bytes], { type: mime }));
  };
  const currentUrls = new Map();
  try {
    for (const [key, dataUrl] of Object.entries(normalizedPayload?.assets || {})) {
      const signature = signatureFor(dataUrl);
      let url = currentUrls.get(signature) || reusableUrls.get(signature);
      if (!url) {
        url = createArtUrl(dataUrl);
        createdAssetUrls.add(url);
      }
      assetSignatures[key] = signature;
      assetUrls[key] = url;
      currentUrls.set(signature, url);
    }
  } catch (error) {
    for (const url of createdAssetUrls) URL.revokeObjectURL(url);
    throw error;
  }
  const roleUrl = (role) => assetUrls[normalizedPayload?.roles?.[role]]
    || assetUrls[normalizedPayload?.roles?.homeBackground]
    || Object.values(assetUrls)[0];
  const artUrls = {
    homeHero: roleUrl("homeHero"),
    homeBackground: roleUrl("homeBackground"),
    taskBackground: roleUrl("taskBackground"),
  };
  if (!artUrls.homeHero || !artUrls.homeBackground || !artUrls.taskBackground) {
    for (const url of createdAssetUrls) URL.revokeObjectURL(url);
    throw new Error("Paletide artwork roles are incomplete");
  }
  const artUrl = artUrls.homeBackground;

  if (previous?.observer) previous.observer.disconnect();
  if (previous?.rootObserver) previous.rootObserver.disconnect();
  if (previous?.resizeObserver) previous.resizeObserver.disconnect();
  if (previous?.timer) clearInterval(previous.timer);
  if (previous?.scheduler?.timeout) clearTimeout(previous.scheduler.timeout);
  if (previous?.scheduler?.frame != null && typeof cancelAnimationFrame === "function") {
    cancelAnimationFrame(previous.scheduler.frame);
  }
  if (previous?.analysisTimer) clearTimeout(previous.analysisTimer);
  if (previous?.resizeTimeout) clearTimeout(previous.resizeTimeout);
  if (previous?.resizeHandler) window.removeEventListener("resize", previous.resizeHandler);
  if (previous?.mediaHandler && previous?.mediaQuery) {
    try { previous.mediaQuery.removeEventListener("change", previous.mediaHandler); } catch {}
  }
  if (previous?.motionMediaHandler && previous?.motionMediaQuery) {
    try { previous.motionMediaQuery.removeEventListener("change", previous.motionMediaHandler); } catch {}
  }
  if (previous?.visibilityHandler) {
    try { document.removeEventListener("visibilitychange", previous.visibilityHandler); } catch {}
  }
  document.documentElement?.removeAttribute(RESIZING_ATTR);
  for (const name of EFFECT_ATTRS) document.documentElement?.removeAttribute(name);
  for (const name of COMPOSITION_ATTRS) document.documentElement?.removeAttribute(name);
  for (const name of THEME_VARIABLES) document.documentElement?.style.removeProperty(name);
  document.getElementById(CHROME_ID)?.remove();
  document.getElementById(EFFECTS_ID)?.remove();
  for (const id of Object.values(COMPOSITION_DECORATION_IDS)) document.getElementById(id)?.remove();

  const cssString = (value) => JSON.stringify(String(value ?? ""));

  const setStyleProperty = (root, name, value) => {
    if (root.style.getPropertyValue(name) !== value) {
      root.style.setProperty(name, value);
      metrics.styleWrites += 1;
    }
  };

  const setAttribute = (root, name, value) => {
    const normalized = String(value);
    if (root.getAttribute(name) !== normalized) {
      root.setAttribute(name, normalized);
      metrics.attributeWrites += 1;
    }
  };

  const parseRgb = (value) => {
    if (!value || value === "transparent") return null;
    const hex = String(value).trim().match(/^#([0-9a-f]{6})$/i);
    if (hex) {
      const number = Number.parseInt(hex[1], 16);
      return { r: number >> 16, g: (number >> 8) & 255, b: number & 255 };
    }
    const m = String(value).match(/rgba?\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)/i);
    if (!m) return null;
    return { r: Number(m[1]), g: Number(m[2]), b: Number(m[3]) };
  };

  const clamp = (value, min, max) => Math.min(max, Math.max(min, value));

  const finiteNumber = (value, fallback, min, max) => Number.isFinite(value)
    ? clamp(value, min, max) : fallback;

  const normalizedEffects = (() => {
    if (!EFFECTS) return null;
    const artworkDefaults = {
      opacity: 1,
      brightness: 1,
      saturation: 1,
      blur: 0,
      scrim: 0,
    };
    const normalizeArtwork = (value = {}, fallback = artworkDefaults) => ({
      opacity: finiteNumber(value.opacity, fallback.opacity, 0, 1),
      brightness: finiteNumber(value.brightness, fallback.brightness, 0.5, 1.5),
      saturation: finiteNumber(value.saturation, fallback.saturation, 0, 2),
      blur: finiteNumber(value.blur, fallback.blur, 0, 16),
      scrim: finiteNumber(value.scrim, fallback.scrim, 0, 0.85),
    });
    const artwork = normalizeArtwork(EFFECTS.artwork);
    const roleArtwork = {};
    for (const role of ["homeHero", "homeBackground", "taskBackground"]) {
      const override = ARTWORKS[role]?.effects;
      roleArtwork[role] = normalizeArtwork(
        override && typeof override === "object" && !Array.isArray(override) ? override : {},
        artwork,
      );
    }
    const surface = EFFECTS.surface && typeof EFFECTS.surface === "object" ? EFFECTS.surface : {};
    const glow = EFFECTS.glow && typeof EFFECTS.glow === "object" ? EFFECTS.glow : {};
    const motion = EFFECTS.motion && typeof EFFECTS.motion === "object" ? EFFECTS.motion : {};
    return {
      artwork: roleArtwork,
      surface: {
        material: ["solid", "glass", "crystal"].includes(surface.material) ? surface.material : "glass",
        opacity: finiteNumber(surface.opacity, 0.8, 0.35, 1),
        blur: finiteNumber(surface.blur, 16, 0, 30),
        border: finiteNumber(surface.border, 0.5, 0, 1),
        cornerRadius: finiteNumber(surface.cornerRadius, 12, 8, 20),
        shadow: finiteNumber(surface.shadow, 0.5, 0, 1),
      },
      glow: {
        mode: ["off", "soft", "vivid"].includes(glow.mode) ? glow.mode : "off",
        intensity: finiteNumber(glow.intensity, 0.5, 0, 1),
      },
      motion: {
        mode: ["off", "subtle", "dynamic"].includes(motion.mode) ? motion.mode : "off",
        intensity: finiteNumber(motion.intensity, 0.5, 0, 1),
      },
    };
  })();

  const plainObject = (value) => value && typeof value === "object" && !Array.isArray(value)
    ? value : {};

  const normalizedComposition = (() => {
    if (!IS_COMPOSITION) return null;
    const components = plainObject(THEME.components);
    const layout = plainObject(components.layout);
    const defaultSurface = normalizedEffects?.surface || {
      material: "glass", opacity: 0.8, blur: 16, border: 0.5, cornerRadius: 12, shadow: 0.5,
    };
    const defaultGlow = normalizedEffects?.glow || { mode: "off", intensity: 0.5 };
    const normalizeSurface = (value) => {
      const surface = plainObject(value);
      return {
        material: ["solid", "glass", "crystal"].includes(surface.material)
          ? surface.material : defaultSurface.material,
        opacity: finiteNumber(surface.opacity, defaultSurface.opacity, 0.35, 1),
        blur: finiteNumber(surface.blur, defaultSurface.blur, 0, 30),
        border: finiteNumber(surface.border, defaultSurface.border, 0, 1),
        cornerRadius: finiteNumber(surface.cornerRadius, defaultSurface.cornerRadius, 8, 20),
        shadow: finiteNumber(surface.shadow, defaultSurface.shadow, 0, 1),
      };
    };
    const normalizeGlow = (value) => {
      const glow = plainObject(value);
      const intensity = finiteNumber(glow.intensity, defaultGlow.intensity, 0, 1);
      return {
        mode: intensity > 0 && ["off", "soft", "vivid"].includes(glow.mode)
          ? glow.mode : "off",
        intensity,
      };
    };
    const normalizeComponent = (value) => {
      const component = plainObject(value);
      return {
        surface: normalizeSurface(component.surface),
        glow: normalizeGlow(component.glow),
      };
    };
    const themeVariants = plainObject(THEME.variants);
    const payloadVariants = plainObject(normalizedPayload?.variants);
    const variants = {};
    for (const variantName of ["wide", "compact"]) {
      const variant = plainObject(themeVariants[variantName]);
      const payloadVariant = plainObject(payloadVariants[variantName]);
      const roles = plainObject(payloadVariant.roles);
      const decorationAssets = plainObject(payloadVariant.decorations);
      const decorations = plainObject(variant.decorations);
      const decoration = (slot) => {
        const config = plainObject(decorations[slot]);
        if (!decorations[slot]) return null;
        return {
          url: assetUrls[decorationAssets[slot]] || null,
          opacity: finiteNumber(config.opacity, 1, 0, 1),
          motion: ["off", "float", "pulse"].includes(config.motion) ? config.motion : "off",
        };
      };
      variants[variantName] = {
        artworks: plainObject(variant.artworks),
        artUrls: {
          homeHero: assetUrls[roles.homeHero] || artUrls.homeHero,
          homeBackground: assetUrls[roles.homeBackground] || artUrls.homeBackground,
          suggestionCards: assetUrls[roles.suggestionCards] || null,
          composer: assetUrls[roles.composer] || null,
          sidebar: assetUrls[roles.sidebar] || null,
        },
        decorations: {
          homeHeaderBadge: decoration("homeHeaderBadge"),
          composerCornerDecal: decoration("composerCornerDecal"),
        },
      };
    }
    return {
      layout: {
        heroHeight: finiteNumber(layout.heroHeight, 360, 260, 520),
        contentWidth: finiteNumber(layout.contentWidth, 1180, 840, 1320),
        outerMargin: finiteNumber(layout.outerMargin, 22, 16, 48),
        cardGap: finiteNumber(layout.cardGap, 14, 8, 24),
        cardOverlap: finiteNumber(layout.cardOverlap, 0, 0, 96),
      },
      components: {
        homeHero: normalizeComponent(components.homeHero),
        suggestionCards: normalizeComponent(components.suggestionCards),
        composer: normalizeComponent(components.composer),
        sidebar: normalizeComponent(components.sidebar),
      },
      variants,
    };
  })();

  const compositionLayoutName = () => Number.isFinite(window.innerWidth) &&
    window.innerWidth < COMPOSITION_BREAKPOINT ? "compact" : "wide";
  const compatibilityDegradations = new Set();

  const rgbString = (value) => {
    const rgb = parseRgb(value);
    return rgb ? `${Math.round(rgb.r)} ${Math.round(rgb.g)} ${Math.round(rgb.b)}` : null;
  };

  const rgbToHex = ({ r, g, b }) => `#${[r, g, b]
    .map((value) => clamp(Math.round(value), 0, 255).toString(16).padStart(2, "0"))
    .join("")}`;

  const rgbToHsl = ({ r, g, b }) => {
    const values = [r, g, b].map((value) => value / 255);
    const max = Math.max(...values);
    const min = Math.min(...values);
    const lightness = (max + min) / 2;
    if (max === min) return { h: 0, s: 0, l: lightness };
    const delta = max - min;
    const saturation = lightness > 0.5 ? delta / (2 - max - min) : delta / (max + min);
    let hue;
    if (max === values[0]) hue = (values[1] - values[2]) / delta + (values[1] < values[2] ? 6 : 0);
    else if (max === values[1]) hue = (values[2] - values[0]) / delta + 2;
    else hue = (values[0] - values[1]) / delta + 4;
    return { h: hue * 60, s: saturation, l: lightness };
  };

  const hslToRgb = ({ h, s, l }) => {
    const hue = ((h % 360) + 360) % 360 / 360;
    if (s === 0) {
      const neutral = Math.round(l * 255);
      return { r: neutral, g: neutral, b: neutral };
    }
    const q = l < 0.5 ? l * (1 + s) : l + s - l * s;
    const p = 2 * l - q;
    const channel = (offset) => {
      let t = hue + offset;
      if (t < 0) t += 1;
      if (t > 1) t -= 1;
      if (t < 1 / 6) return p + (q - p) * 6 * t;
      if (t < 1 / 2) return q;
      if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6;
      return p;
    };
    return { r: channel(1 / 3) * 255, g: channel(0) * 255, b: channel(-1 / 3) * 255 };
  };

  const luminance = ({ r, g, b }) => {
    const lin = [r, g, b].map((c) => {
      const x = c / 255;
      return x <= 0.03928 ? x / 12.92 : ((x + 0.055) / 1.055) ** 2.4;
    });
    return 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2];
  };

  /** Detect Codex app light/dark shell for CSS branching. */
  const detectShellMode = () => {
    const root = document.documentElement;
    const body = document.body;
    const cls = `${root.className || ""} ${body?.className || ""}`.toLowerCase();

    if (/\b(dark|theme-dark|appearance-dark)\b/.test(cls)) return "dark";
    if (/\b(light|theme-light|appearance-light)\b/.test(cls)) return "light";

    const dataTheme = (
      root.getAttribute("data-theme") ||
      root.getAttribute("data-appearance") ||
      root.getAttribute("data-color-mode") ||
      body?.getAttribute("data-theme") ||
      body?.getAttribute("data-appearance") ||
      ""
    ).toLowerCase();
    if (dataTheme.includes("dark")) return "dark";
    if (dataTheme.includes("light")) return "light";

    // Radios in profile menu (if present in DOM)
    const checked = document.querySelector('input[name="appearance-theme"]:checked');
    if (checked) {
      const label = (checked.getAttribute("aria-label") || checked.value || "").toLowerCase();
      if (label.includes("暗") || label.includes("dark")) return "dark";
      if (label.includes("浅") || label.includes("light")) return "light";
      if (label.includes("系统") || label.includes("system")) {
        return window.matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
      }
    }

    // The skin itself declares color-scheme on :root.  Once installed,
    // reading getComputedStyle(root) directly would therefore keep `auto`
    // themes locked to the previous shell mode. Temporarily remove only our
    // own root class/attribute, sample the native computed scheme, then restore
    // synchronously. Mutation records created by this probe are drained below
    // so the root observer does not schedule a redundant ensure pass.
    try {
      const hadSkin = root.classList.contains("codex-dream-skin");
      const savedShell = root.getAttribute(SHELL_ATTR);
      samplingNativeShell = true;
      if (hadSkin) root.classList.remove("codex-dream-skin");
      if (savedShell !== null) root.removeAttribute(SHELL_ATTR);
      let colorScheme = "";
      try {
        colorScheme = getComputedStyle(root).colorScheme || "";
      } finally {
        if (hadSkin) root.classList.add("codex-dream-skin");
        if (savedShell !== null) root.setAttribute(SHELL_ATTR, savedShell);
        rootObserver?.takeRecords?.();
        samplingNativeShell = false;
      }
      if (colorScheme.includes("dark") && !colorScheme.includes("light")) return "dark";
      if (colorScheme.includes("light") && !colorScheme.includes("dark")) return "light";
    } catch {
      samplingNativeShell = false;
    }

    try {
      return window.matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
    } catch {}

    // Only use surface luminance before the skin owns those surfaces. Sampling
    // our own translucent layers would create route-dependent light/dark flips.
    if (!root.classList.contains("codex-dream-skin")) {
      const samples = [
        body,
        document.querySelector("main.main-surface"),
        document.querySelector("aside.app-shell-left-panel"),
      ].filter(Boolean);
      let votesLight = 0;
      let votesDark = 0;
      for (const el of samples) {
        try {
          const rgb = parseRgb(getComputedStyle(el).backgroundColor);
          if (!rgb) continue;
          const L = luminance(rgb);
          if (L >= 0.55) votesLight += 1;
          else if (L <= 0.25) votesDark += 1;
        } catch {}
      }
      if (votesLight > votesDark) return "light";
      if (votesDark > votesLight) return "dark";
    }
    return "light";
  };

  const makeAdaptivePalette = (sample, shell) => {
    const source = sample || { r: 108, g: 126, b: 136 };
    const hsl = rgbToHsl(source);
    const hue = hsl.s < 0.12 ? 214 : hsl.h;
    const saturation = clamp(hsl.s, 0.38, 0.72);
    const accent = hslToRgb({ h: hue, s: saturation, l: shell === "light" ? 0.42 : 0.66 });
    const accentAlt = hslToRgb({ h: hue + 12, s: saturation * 0.82, l: shell === "light" ? 0.52 : 0.73 });
    const secondary = hslToRgb({ h: hue - 24, s: saturation * 0.64, l: shell === "light" ? 0.56 : 0.62 });
    const highlight = hslToRgb({ h: hue + 24, s: saturation * 0.76, l: shell === "light" ? 0.36 : 0.58 });
    const neutral = (lightness, chroma = 0.08) => rgbToHex(hslToRgb({ h: hue, s: chroma, l: lightness }));
    return shell === "light" ? {
      background: neutral(0.965, 0.07),
      panel: neutral(0.987, 0.035),
      panelAlt: neutral(0.945, 0.09),
      accent: rgbToHex(accent),
      accentAlt: rgbToHex(accentAlt),
      secondary: rgbToHex(secondary),
      highlight: rgbToHex(highlight),
      text: neutral(0.13, 0.10),
      muted: neutral(0.42, 0.08),
      line: `rgba(${Math.round(accent.r)}, ${Math.round(accent.g)}, ${Math.round(accent.b)}, .24)`,
    } : {
      background: neutral(0.055, 0.045),
      panel: neutral(0.085, 0.04),
      panelAlt: neutral(0.125, 0.05),
      accent: rgbToHex(accent),
      accentAlt: rgbToHex(accentAlt),
      secondary: rgbToHex(secondary),
      highlight: rgbToHex(highlight),
      text: neutral(0.93, 0.025),
      muted: neutral(0.69, 0.03),
      line: `rgba(${Math.round(accent.r)}, ${Math.round(accent.g)}, ${Math.round(accent.b)}, .28)`,
    };
  };

  const resolvedShell = () => {
    if (THEME.appearance === "light" || THEME.appearance === "dark") return THEME.appearance;
    // Image luminance may tune accents and scrims, but auto appearance follows
    // Codex/ChatGPT (or the OS fallback) so a bright wallpaper cannot flip a
    // native dark session back to a light shell after analysis.
    return detectShellMode();
  };

  const applyTheme = (root, shell) => {
    const colors = THEME.colors || {};
    const explicit = new Set(Array.isArray(THEME.explicitColorKeys) ? THEME.explicitColorKeys : []);
    const adaptive = makeAdaptivePalette(artAnalysis?.accentRgb, shell);
    const legacyLight = !THEME.appearance && shell === "light";
    const structural = new Set(["background", "panel", "panelAlt", "text", "muted"]);
    const pick = (name) => {
      const allowExplicit = explicit.has(name) && !(legacyLight && structural.has(name));
      return allowExplicit && typeof colors[name] === "string" ? colors[name] : adaptive[name];
    };
    const accent = pick("accent");
    const accentAlt = explicit.has("accentAlt") ? pick("accentAlt") : (explicit.has("accent") ? accent : adaptive.accentAlt);
    const variables = {
      "--ds-bg": pick("background"),
      "--ds-panel": pick("panel"),
      "--ds-panel-2": pick("panelAlt"),
      "--ds-green": accent,
      "--ds-lime": accentAlt,
      "--ds-cyan": pick("secondary"),
      "--ds-purple": pick("highlight"),
      "--ds-text": pick("text"),
      "--ds-muted": pick("muted"),
      "--ds-line": explicit.has("line") && typeof colors.line === "string" ? colors.line : adaptive.line,
    };

    for (const [name, value] of Object.entries(variables)) {
      if (typeof value === "string" && value) setStyleProperty(root, name, value);
    }
    const rgbVariables = {
      "--ds-bg-rgb": variables["--ds-bg"],
      "--ds-panel-rgb": variables["--ds-panel"],
      "--ds-panel-2-rgb": variables["--ds-panel-2"],
      "--ds-accent-rgb": variables["--ds-green"],
      "--ds-accent-alt-rgb": variables["--ds-lime"],
      "--ds-secondary-rgb": variables["--ds-cyan"],
      "--ds-highlight-rgb": variables["--ds-purple"],
      "--ds-text-rgb": variables["--ds-text"],
      "--ds-muted-rgb": variables["--ds-muted"],
      "--ds-line-rgb": variables["--ds-line"],
    };
    for (const [name, value] of Object.entries(rgbVariables)) {
      const rgb = rgbString(value);
      if (rgb) setStyleProperty(root, name, rgb);
    }
    setStyleProperty(root, "--dream-skin-name", cssString(THEME.name || "Paletide"));
    setStyleProperty(root, "--dream-skin-tagline", cssString(THEME.tagline || "Make something wonderful."));
    setStyleProperty(root, "--dream-skin-project-prefix", cssString(THEME.projectPrefix || "选择项目 · "));
    setStyleProperty(root, "--dream-skin-project-label", cssString(THEME.projectLabel || "◉  选择项目"));
  };

  let motionMediaQuery = null;
  const syncEffectsPausedState = (root = document.documentElement) => {
    if ((!normalizedEffects && !normalizedComposition) || !root) return;
    const paused = root.getAttribute(RESIZING_ATTR) === "true" || document.hidden === true ||
      motionMediaQuery?.matches === true;
    setAttribute(root, "data-dream-effects-paused", paused ? "true" : "false");
  };

  const applyEffects = (root) => {
    // Composition artwork is rendered by the native Core Graphics compositor.
    // Reapplying the v1 studio filter stack here would darken and crop the
    // already-baked output differently from the designer preview.
    if (!normalizedEffects || normalizedComposition) return;
    const { surface, glow, motion, artwork } = normalizedEffects;
    const glowMode = glow.intensity > 0 ? glow.mode : "off";
    const motionMode = !normalizedComposition && motion.intensity > 0 ? motion.mode : "off";
    setAttribute(root, "data-dream-effects", "true");
    setAttribute(root, "data-dream-surface-material", surface.material);
    setAttribute(root, "data-dream-glow", glowMode);
    setAttribute(root, "data-dream-motion", motionMode);
    setStyleProperty(root, "--ds-surface-opacity", String(surface.opacity));
    setStyleProperty(root, "--ds-surface-blur", `${surface.blur}px`);
    setStyleProperty(root, "--ds-surface-border", String(surface.border));
    setStyleProperty(root, "--ds-surface-radius", `${surface.cornerRadius}px`);
    setStyleProperty(root, "--ds-surface-shadow", String(surface.shadow));
    setStyleProperty(root, "--ds-glow-intensity", String(glow.intensity));
    setStyleProperty(root, "--ds-motion-intensity", String(normalizedComposition ? 0 : motion.intensity));
    setStyleProperty(root, "--ds-motion-duration", `${Number((24 - motion.intensity * 10).toFixed(2))}s`);
    const rolePrefix = {
      homeHero: "home-hero",
      homeBackground: "home-background",
      taskBackground: "task-background",
    };
    for (const [role, values] of Object.entries(artwork)) {
      const prefix = `--ds-${rolePrefix[role]}-art`;
      setStyleProperty(root, `${prefix}-opacity`, String(values.opacity));
      setStyleProperty(root, `${prefix}-brightness`, String(values.brightness));
      setStyleProperty(root, `${prefix}-saturation`, String(values.saturation));
      setStyleProperty(root, `${prefix}-blur`, `${values.blur}px`);
      setStyleProperty(root, `${prefix}-scrim`, String(values.scrim));
    }
    syncEffectsPausedState(root);
  };

  const applyComposition = (root, layoutName) => {
    if (!normalizedComposition) return;
    const { layout, components } = normalizedComposition;
    setAttribute(root, "data-dream-composition", "true");
    setAttribute(root, "data-dream-composition-layout", layoutName);
    if (COMPOSITION_TASK_BACKGROUND_HIDDEN) {
      setAttribute(root, "data-dream-composition-task-background-hidden", "true");
    } else {
      root.removeAttribute("data-dream-composition-task-background-hidden");
    }
    setStyleProperty(root, "--ds-composition-hero-height", `${layout.heroHeight}px`);
    setStyleProperty(root, "--ds-composition-content-width", `${layout.contentWidth}px`);
    setStyleProperty(root, "--ds-composition-outer-margin", `${layout.outerMargin}px`);
    setStyleProperty(root, "--ds-composition-card-gap", `${layout.cardGap}px`);
    setStyleProperty(root, "--ds-composition-card-overlap", `${layout.cardOverlap}px`);
    const componentNames = {
      homeHero: "home-hero",
      suggestionCards: "suggestion-cards",
      composer: "composer",
      sidebar: "sidebar",
    };
    for (const [name, component] of Object.entries(components)) {
      const cssName = componentNames[name];
      const { surface, glow } = component;
      setAttribute(root, `data-dream-component-${cssName}-material`, surface.material);
      setAttribute(root, `data-dream-component-${cssName}-glow`, glow.mode);
      setStyleProperty(root, `--ds-${cssName}-surface-opacity`, String(surface.opacity));
      setStyleProperty(root, `--ds-${cssName}-surface-blur`, `${surface.blur}px`);
      setStyleProperty(root, `--ds-${cssName}-surface-border`, String(surface.border));
      setStyleProperty(root, `--ds-${cssName}-surface-radius`, `${surface.cornerRadius}px`);
      setStyleProperty(root, `--ds-${cssName}-surface-shadow`, String(surface.shadow));
      setStyleProperty(root, `--ds-${cssName}-glow-intensity`, String(glow.intensity));
    }
    syncEffectsPausedState(root);
  };

  const applyArtMetadata = (root, compositionLayout = null) => {
    const variant = compositionLayout ? normalizedComposition?.variants?.[compositionLayout] : null;
    const activeArtworks = variant ? { ...ARTWORKS, ...variant.artworks } : ARTWORKS;
    const variantMetadata = compositionLayout
      ? plainObject(THEME.variantArtworkMetadata?.[compositionLayout]) : {};
    const profile = artAnalysis || ART_METADATA;
    const inferredSafe = profile?.safeArea || "center";
    const safeArea = ART.safeArea && ART.safeArea !== "auto" ? ART.safeArea : inferredSafe;
    const canonicalSafe = ["left", "right", "center", "none"].includes(safeArea)
      ? safeArea : "center";
    const focusX = typeof activeArtworks.homeHero?.focusX === "number" ? activeArtworks.homeHero.focusX
      : typeof ART.focusX === "number" ? ART.focusX
      : profile?.focusX ?? (safeArea === "left" ? 0.72 : safeArea === "right" ? 0.28 : 0.5);
    const focusY = typeof activeArtworks.homeHero?.focusY === "number" ? activeArtworks.homeHero.focusY
      : typeof ART.focusY === "number" ? ART.focusY : profile?.focusY ?? 0.5;
    const roleFocus = (role) => ({
      x: typeof activeArtworks[role]?.focusX === "number" ? activeArtworks[role].focusX
        : typeof ART.focusX === "number" ? ART.focusX : 0.5,
      y: typeof activeArtworks[role]?.focusY === "number" ? activeArtworks[role].focusY
        : typeof ART.focusY === "number" ? ART.focusY : 0.5,
    });
    const homeBackgroundFocus = roleFocus("homeBackground");
    const taskBackgroundFocus = roleFocus("taskBackground");
    const homeBackgroundProfile = variantMetadata.homeBackground || ARTWORK_METADATA.homeBackground || ART_METADATA;
    const taskBackgroundProfile = ARTWORK_METADATA.taskBackground || ART_METADATA;
    const homeHeroProfile = variantMetadata.homeHero || ARTWORK_METADATA.homeHero || ART_METADATA;
    const taskMode = ART.taskMode && ART.taskMode !== "auto"
      ? ART.taskMode : taskBackgroundProfile?.taskMode || "ambient";
    const wide = profile?.wide || false;
    const aspect = profile?.aspect || "unknown";
    const focusXValue = `${(clamp(focusX, 0, 1) * 100).toFixed(2)}%`;
    const focusYValue = `${(clamp(focusY, 0, 1) * 100).toFixed(2)}%`;
    const roleZoom = (role) => {
      const value = typeof activeArtworks[role]?.zoom === "number" ? activeArtworks[role].zoom
        : typeof ART.zoom === "number" ? ART.zoom : 1;
      return Number.isFinite(value) ? clamp(value, 1, 3) : 1;
    };
    const roleRatio = (profile, fallback) => Number.isFinite(profile?.ratio) && profile.ratio > 0
      ? profile.ratio : fallback;
    const cssNumber = (value) => Number(value.toFixed(4));
    const heroZoom = roleZoom("homeHero");
    const homeBackgroundZoom = roleZoom("homeBackground");
    const taskBackgroundZoom = roleZoom("taskBackground");
    const heroRatio = roleRatio(homeHeroProfile, 5.6);
    const homeBackgroundRatio = roleRatio(homeBackgroundProfile, 1);
    const taskBackgroundRatio = roleRatio(taskBackgroundProfile, 1);
    const viewportCoverSize = (ratio, zoom) => [
      `max(${cssNumber(100 * zoom)}vw, ${cssNumber(100 * ratio * zoom)}vh)`,
      `max(${cssNumber(100 * zoom / ratio)}vw, ${cssNumber(100 * zoom)}vh)`,
    ].join(" ");
    const taskFocusY = clamp(taskBackgroundFocus.y, 0, 1);
    const taskClipFactor = (taskBackgroundZoom - 1) / taskBackgroundZoom;

    setAttribute(root, "data-dream-art-wide", wide ? "true" : "false");
    setAttribute(root, "data-dream-art-safe", canonicalSafe);
    setAttribute(root, "data-dream-task-mode", taskMode);
    setAttribute(root, "data-dream-art-safe-area", safeArea);
    setAttribute(root, "data-dream-art-task-mode", taskMode);
    setAttribute(root, "data-dream-art-aspect", aspect);
    setAttribute(root, "data-dream-art-ready", artAnalysis ? "true" : "false");
    setAttribute(root, "data-dream-artwork-layout",
      normalizedComposition || THEME.artworkLayout === "layered" ? "layered" : "legacy");
    setAttribute(root, "data-dream-home-background-wide",
      normalizedComposition || homeBackgroundProfile?.wide ? "true" : "false");
    setAttribute(root, "data-dream-home-background-aspect", homeBackgroundProfile?.aspect || "unknown");
    setAttribute(root, "data-dream-task-background-wide", taskBackgroundProfile?.wide ? "true" : "false");
    setAttribute(root, "data-dream-task-background-aspect", taskBackgroundProfile?.aspect || "unknown");
    setStyleProperty(root, "--dream-art-focus-x", focusXValue);
    setStyleProperty(root, "--dream-art-focus-y", focusYValue);
    setStyleProperty(root, "--dream-art-position", `${focusXValue} ${focusYValue}`);
    setStyleProperty(root, "--dream-skin-focus-x", focusXValue);
    setStyleProperty(root, "--dream-skin-focus-y", focusYValue);
    setStyleProperty(root, "--dream-skin-art-position", `${focusXValue} ${focusYValue}`);
    const hasExplicitHeroFocus = typeof activeArtworks.homeHero?.focusX === "number" ||
      typeof activeArtworks.homeHero?.focusY === "number";
    setStyleProperty(root, "--ds-home-hero-position", hasExplicitHeroFocus
      ? `${focusXValue} ${focusYValue}` : "var(--ds-art-position)");
    setStyleProperty(root, "--ds-home-background-position",
      `${(clamp(homeBackgroundFocus.x, 0, 1) * 100).toFixed(2)}% ${(clamp(homeBackgroundFocus.y, 0, 1) * 100).toFixed(2)}%`);
    setStyleProperty(root, "--ds-task-background-position",
      `${(clamp(taskBackgroundFocus.x, 0, 1) * 100).toFixed(2)}% ${(clamp(taskBackgroundFocus.y, 0, 1) * 100).toFixed(2)}%`);
    setStyleProperty(root, "--ds-home-hero-zoom", String(cssNumber(heroZoom)));
    setStyleProperty(root, "--ds-home-background-zoom", String(cssNumber(homeBackgroundZoom)));
    setStyleProperty(root, "--ds-task-background-zoom", String(cssNumber(taskBackgroundZoom)));
    setStyleProperty(root, "--ds-home-hero-size", normalizedComposition ? "cover" : [
      `${cssNumber(100 * heroZoom * Math.max(1, heroRatio / 5.6))}%`,
      `${cssNumber(100 * heroZoom * Math.max(1, 5.6 / heroRatio))}%`,
    ].join(" "));
    setStyleProperty(root, "--ds-home-background-size", normalizedComposition
      ? "cover" : viewportCoverSize(homeBackgroundRatio, homeBackgroundZoom));
    setStyleProperty(root, "--ds-task-background-size", viewportCoverSize(taskBackgroundRatio, taskBackgroundZoom));
    setStyleProperty(root, "--ds-task-banner-clip-top",
      `${cssNumber(taskFocusY * taskClipFactor * 100)}%`);
    setStyleProperty(root, "--ds-task-banner-clip-bottom",
      `${cssNumber((1 - taskFocusY) * taskClipFactor * 100)}%`);
  };

  const analyzeArt = () => new Promise((resolve) => {
    const startedAt = now();
    metrics.analysisRuns += 1;
    if (typeof window.Image !== "function" || !document?.createElement) {
      metrics.analysisMs = Number((now() - startedAt).toFixed(3));
      resolve(null);
      return;
    }
    const image = new window.Image();
    let settled = false;
    const finish = (value) => {
      if (settled) return;
      settled = true;
      if (analysisTimer) clearTimeout(analysisTimer);
      analysisTimer = null;
      metrics.analysisMs = Number((now() - startedAt).toFixed(3));
      resolve(value);
    };
    analysisTimer = setTimeout(() => finish(null), 6000);
    image.onerror = () => finish(null);
    image.onload = () => {
      try {
        const ratio = image.naturalWidth / image.naturalHeight;
        if (!Number.isFinite(ratio) || ratio <= 0) throw new Error("Invalid image dimensions");
        const maxDimension = 96;
        const width = Math.max(16, Math.round(ratio >= 1 ? maxDimension : maxDimension * ratio));
        const height = Math.max(16, Math.round(ratio >= 1 ? maxDimension / ratio : maxDimension));
        const canvas = document.createElement("canvas");
        canvas.width = width;
        canvas.height = height;
        const context = canvas.getContext?.("2d", { willReadFrequently: true });
        if (!context) throw new Error("Canvas is unavailable");
        context.drawImage(image, 0, 0, width, height);
        const data = context.getImageData(0, 0, width, height).data;
        const samples = new Array(width * height);
        const bins = Array.from({ length: 24 }, () => ({ weight: 0, r: 0, g: 0, b: 0 }));
        let lightTotal = 0;
        let count = 0;

        for (let y = 0; y < height; y += 1) {
          for (let x = 0; x < width; x += 1) {
            const offset = (y * width + x) * 4;
            if (data[offset + 3] < 32) continue;
            const rgb = { r: data[offset], g: data[offset + 1], b: data[offset + 2] };
            const light = (0.2126 * rgb.r + 0.7152 * rgb.g + 0.0722 * rgb.b) / 255;
            const hsl = rgbToHsl(rgb);
            samples[y * width + x] = { light, saturation: hsl.s };
            lightTotal += light;
            count += 1;
            if (hsl.s >= 0.16 && hsl.l >= 0.16 && hsl.l <= 0.86) {
              const bin = bins[Math.min(23, Math.floor(hsl.h / 15))];
              const weight = hsl.s * (1 - Math.abs(hsl.l - 0.52) * 0.85);
              bin.weight += weight;
              bin.r += rgb.r * weight;
              bin.g += rgb.g * weight;
              bin.b += rgb.b * weight;
            }
          }
        }
        if (!count) throw new Error("Image has no visible pixels");
        const brightness = lightTotal / count;
        const information = (start, end) => {
          let total = 0;
          let totalSquared = 0;
          let edges = 0;
          let edgeCount = 0;
          let pixels = 0;
          for (let y = 0; y < height; y += 1) {
            for (let x = start; x < end; x += 1) {
              const sample = samples[y * width + x];
              if (!sample) continue;
              total += sample.light;
              totalSquared += sample.light * sample.light;
              pixels += 1;
              const previous = x > start ? samples[y * width + x - 1] : null;
              const above = y > 0 ? samples[(y - 1) * width + x] : null;
              if (previous) { edges += Math.abs(sample.light - previous.light); edgeCount += 1; }
              if (above) { edges += Math.abs(sample.light - above.light); edgeCount += 1; }
            }
          }
          const mean = pixels ? total / pixels : 0;
          const variance = pixels ? Math.max(0, totalSquared / pixels - mean * mean) : 1;
          return Math.sqrt(variance) * 0.58 + (edgeCount ? edges / edgeCount : 1) * 0.42;
        };
        const zoneWidth = Math.max(1, Math.floor(width * 0.38));
        const leftInformation = information(0, zoneWidth);
        const rightInformation = information(width - zoneWidth, width);
        let safeArea = "center";
        if (leftInformation < rightInformation * 0.86) safeArea = "left";
        else if (rightInformation < leftInformation * 0.86) safeArea = "right";

        let saliencyTotal = 0;
        let saliencyX = 0;
        let saliencyY = 0;
        for (let y = 0; y < height; y += 1) {
          for (let x = 0; x < width; x += 1) {
            const sample = samples[y * width + x];
            if (!sample) continue;
            const previous = x > 0 ? samples[y * width + x - 1] : null;
            const above = y > 0 ? samples[(y - 1) * width + x] : null;
            const edge = (previous ? Math.abs(sample.light - previous.light) : 0) +
              (above ? Math.abs(sample.light - above.light) : 0);
            const weight = 0.01 + Math.abs(sample.light - brightness) * 0.48 +
              sample.saturation * 0.34 + edge * 0.28;
            saliencyTotal += weight;
            saliencyX += (x + 0.5) / width * weight;
            saliencyY += (y + 0.5) / height * weight;
          }
        }
        let focusX = saliencyTotal ? saliencyX / saliencyTotal : 0.5;
        let focusY = saliencyTotal ? saliencyY / saliencyTotal : 0.5;
        if (safeArea === "left") focusX = Math.max(0.64, focusX);
        if (safeArea === "right") focusX = Math.min(0.36, focusX);
        focusX = clamp(focusX, 0.12, 0.88);
        focusY = clamp(focusY, 0.18, 0.82);

        const accentBin = bins.reduce((best, candidate) => candidate.weight > best.weight ? candidate : best, bins[0]);
        const accentRgb = accentBin.weight > 0 ? {
          r: accentBin.r / accentBin.weight,
          g: accentBin.g / accentBin.weight,
          b: accentBin.b / accentBin.weight,
        } : null;
        const aspect = ratio >= 2.25 ? "ultrawide" : ratio >= 1.45 ? "wide"
          : ratio >= 1.08 ? "landscape" : ratio >= 0.9 ? "square" : "portrait";
        finish({
          width: image.naturalWidth,
          height: image.naturalHeight,
          ratio,
          wide: ratio >= 1.75,
          aspect,
          brightness,
          shell: brightness >= 0.58 ? "light" : "dark",
          safeArea,
          focusX,
          focusY,
          taskMode: ratio >= 2.25 ? "banner" : "ambient",
          accentRgb,
        });
      } catch {
        finish(null);
      }
    };
    image.src = artUrls.homeHero;
  });

  const ensureStyle = (root) => {
    let style = document.getElementById(STYLE_ID);
    if (!style) {
      style = document.createElement("style");
      style.id = STYLE_ID;
      style.textContent = cssText;
      style.dataset.dreamSkinVersion = VERSION;
      (document.head || root).appendChild(style);
    } else if (style.dataset.dreamSkinStyleRevision !== STYLE_REVISION) {
      style.textContent = cssText;
    }
    style.dataset.dreamSkinVersion = VERSION;
    style.dataset.dreamSkinStyleRevision = STYLE_REVISION;
    return style;
  };

  const applyRootState = (root) => {
    metrics.rootPasses += 1;
    ensureStyle(root);
    const shell = resolvedShell();
    const compositionLayout = normalizedComposition ? compositionLayoutName() : null;
    const variantArtUrls = compositionLayout
      ? normalizedComposition.variants[compositionLayout].artUrls : artUrls;
    setAttribute(root, SHELL_ATTR, shell);
    setStyleProperty(root, "--dream-skin-art", `url("${variantArtUrls.homeBackground || artUrl}")`);
    setStyleProperty(root, "--dream-skin-home-hero-art", `url("${variantArtUrls.homeHero}")`);
    setStyleProperty(root, "--dream-skin-home-background-art", `url("${variantArtUrls.homeBackground}")`);
    setStyleProperty(root, "--dream-skin-task-background-art", `url("${artUrls.taskBackground}")`);
    for (const [role, variable] of [
      ["suggestionCards", "--dream-skin-suggestion-cards-art"],
      ["composer", "--dream-skin-composer-art"],
      ["sidebar", "--dream-skin-sidebar-art"],
    ]) {
      const url = variantArtUrls[role];
      if (url) setStyleProperty(root, variable, `url("${url}")`);
      else root.style.removeProperty(variable);
    }
    applyTheme(root, shell);
    applyArtMetadata(root, compositionLayout);
    applyEffects(root);
    applyComposition(root, compositionLayout);
    if (!root.classList.contains("codex-dream-skin")) root.classList.add("codex-dream-skin");
    return shell;
  };

  const syncEffectLayer = (home) => {
    const shouldShow = !normalizedComposition && Boolean(home) && normalizedEffects?.motion.mode === "dynamic"
      && normalizedEffects.motion.intensity > 0;
    let layer = document.getElementById(EFFECTS_ID);
    if (!shouldShow) {
      layer?.remove();
      return;
    }
    if (layer) return;
    layer = document.createElement("div");
    layer.id = EFFECTS_ID;
    layer.classList.add("dream-skin-effects");
    layer.setAttribute("aria-hidden", "true");
    layer.setAttribute("role", "presentation");
    for (let index = 0; index < 8; index += 1) {
      const star = document.createElement("i");
      star.setAttribute("aria-hidden", "true");
      layer.appendChild(star);
    }
    document.body?.appendChild(layer);
  };

  const syncCompositionCompatibility = (root, slot, reason = null) => {
    for (const item of [...compatibilityDegradations]) {
      if (item === slot || item.startsWith(`${slot}:`)) compatibilityDegradations.delete(item);
    }
    if (reason) {
      const item = reason === "anchor" ? slot : `${slot}:${reason}`;
      compatibilityDegradations.add(item);
    }
    setAttribute(root, "data-dream-composition-degraded",
      compatibilityDegradations.size > 0 ? "true" : "false");
  };

  const removeCompositionDecorations = () => {
    for (const id of Object.values(COMPOSITION_DECORATION_IDS)) {
      document.getElementById(id)?.remove();
    }
  };

  const syncCompositionDecoration = (root, slot, anchor, decoration) => {
    const id = COMPOSITION_DECORATION_IDS[slot];
    let node = document.getElementById(id);
    if (!decoration) {
      node?.remove();
      syncCompositionCompatibility(root, slot);
      return;
    }
    if (!decoration.url) {
      node?.remove();
      syncCompositionCompatibility(root, slot, "asset");
      return;
    }
    if (!anchor) {
      node?.remove();
      syncCompositionCompatibility(root, slot, "anchor");
      return;
    }
    syncCompositionCompatibility(root, slot);
    if (!node) {
      node = document.createElement("img");
      node.id = id;
      node.classList.add("dream-skin-composition-decoration");
      node.setAttribute("aria-hidden", "true");
      node.setAttribute("role", "presentation");
      node.setAttribute("alt", "");
      node.draggable = false;
      node.decoding = "async";
    }
    if (node.parentElement !== anchor) anchor.appendChild(node);
    if (node.src !== decoration.url) node.src = decoration.url;
    node.setAttribute("data-dream-decoration-slot", slot);
    node.setAttribute("data-dream-decoration-motion", decoration.motion);
    setStyleProperty(node, "--ds-decoration-opacity", String(decoration.opacity));
  };

  const syncCompositionDecorations = (root, home, shellMain) => {
    if (!normalizedComposition) return;
    if (!home) {
      removeCompositionDecorations();
      compatibilityDegradations.clear();
      setAttribute(root, "data-dream-composition-degraded", "false");
      return;
    }
    const layoutName = compositionLayoutName();
    const variant = normalizedComposition.variants[layoutName];
    const headerAnchor = shellMain
      ? document.querySelector("main.main-surface > header.app-header-tint") : null;
    const composerAnchor = document.querySelector(".composer-surface-chrome");
    syncCompositionDecoration(
      root,
      "homeHeaderBadge",
      headerAnchor,
      variant.decorations.homeHeaderBadge,
    );
    syncCompositionDecoration(
      root,
      "composerCornerDecal",
      composerAnchor,
      variant.decorations.composerCornerDecal,
    );
  };

  const syncRouteState = () => {
    metrics.routePasses += 1;
    const root = document.documentElement;
    if (!root) return;
    const shellMain = document.querySelector("main.main-surface") || document.querySelector("main");
    const homeIndicator = document.querySelector('[data-testid="home-icon"]');
    const home = homeIndicator?.closest('[role="main"]') ||
      [...document.querySelectorAll('[role="main"]')].find((candidate) =>
        candidate.querySelector('[data-feature="game-source"]') &&
        candidate.querySelector('.group\\\\/home-suggestions')) || null;
    for (const candidate of document.querySelectorAll('[role="main"].dream-skin-home')) {
      if (candidate !== home) candidate.classList.remove("dream-skin-home");
    }
    if (home) home.classList.add("dream-skin-home");
    const homeUtilityBars = new Set(home
      ? home.querySelectorAll('[class*="_homeUtilityBar_"]')
      : []);
    for (const candidate of document.querySelectorAll(".dream-skin-home-utility")) {
      if (!homeUtilityBars.has(candidate)) candidate.classList.remove("dream-skin-home-utility");
    }
    for (const candidate of homeUtilityBars) candidate.classList.add("dream-skin-home-utility");

    if (normalizedEffects || normalizedComposition) {
      setAttribute(root, "data-dream-route", home ? "home" : "task");
    }
    syncEffectLayer(home);
    syncCompositionDecorations(root, home, shellMain);

    if (!shellMain || !document.body) return;
    shellMain.classList.toggle("dream-skin-home-shell", Boolean(home));
  };

  const ensure = ({ root: rootPass = true, route = true } = {}) => {
    if (window[DISABLED_KEY]) return;
    const root = document.documentElement;
    if (!root) return;
    metrics.ensureCalls += 1;
    if (rootPass) applyRootState(root);
    if (route) syncRouteState();
  };

  const cleanup = () => {
    const state = window[STATE_KEY];
    if (state?.installToken !== installToken) return false;
    window[DISABLED_KEY] = true;
    document.documentElement?.classList.remove("codex-dream-skin");
    document.documentElement?.removeAttribute(SHELL_ATTR);
    document.documentElement?.removeAttribute(RESIZING_ATTR);
    for (const name of ART_ATTRS) document.documentElement?.removeAttribute(name);
    for (const name of EFFECT_ATTRS) document.documentElement?.removeAttribute(name);
    for (const name of COMPOSITION_ATTRS) document.documentElement?.removeAttribute(name);
    for (const name of THEME_VARIABLES) document.documentElement?.style.removeProperty(name);
    document.querySelectorAll(".dream-skin-home").forEach((node) => node.classList.remove("dream-skin-home"));
    document.querySelectorAll(".dream-skin-home-shell").forEach((node) => node.classList.remove("dream-skin-home-shell"));
    document.querySelectorAll(".dream-skin-home-utility").forEach((node) => node.classList.remove("dream-skin-home-utility"));
    document.getElementById(STYLE_ID)?.remove();
    document.getElementById(CHROME_ID)?.remove();
    document.getElementById(EFFECTS_ID)?.remove();
    removeCompositionDecorations();
    state?.observer?.disconnect();
    state?.rootObserver?.disconnect();
    if (state?.timer) clearInterval(state.timer);
    if (state?.scheduler?.timeout) clearTimeout(state.scheduler.timeout);
    if (state?.scheduler?.frame != null && typeof cancelAnimationFrame === "function") {
      cancelAnimationFrame(state.scheduler.frame);
    }
    if (analysisTimer) clearTimeout(analysisTimer);
    if (state?.resizeTimeout) clearTimeout(state.resizeTimeout);
    if (state?.resizeHandler) window.removeEventListener("resize", state.resizeHandler);
    if (state?.mediaHandler && state?.mediaQuery) {
      try { state.mediaQuery.removeEventListener("change", state.mediaHandler); } catch {}
    }
    if (state?.motionMediaHandler && state?.motionMediaQuery) {
      try { state.motionMediaQuery.removeEventListener("change", state.motionMediaHandler); } catch {}
    }
    if (state?.visibilityHandler) {
      try { document.removeEventListener("visibilitychange", state.visibilityHandler); } catch {}
    }
    const currentAssetUrls = Object.values(state?.assetUrls || {});
    if (!currentAssetUrls.length && state?.artUrl) currentAssetUrls.push(state.artUrl);
    for (const url of new Set(currentAssetUrls)) URL.revokeObjectURL(url);
    delete window[STATE_KEY];
    return true;
  };

  const isResizing = () => document.documentElement?.getAttribute(RESIZING_ATTR) === "true";
  const scheduler = { timeout: null, frame: null, root: false, route: false };
  const resetScheduler = () => {
    if (scheduler.frame !== null && typeof cancelAnimationFrame === "function") {
      cancelAnimationFrame(scheduler.frame);
    }
    if (scheduler.timeout) clearTimeout(scheduler.timeout);
    scheduler.frame = null;
    scheduler.timeout = null;
    scheduler.root = false;
    scheduler.route = false;
  };
  const flushScheduledEnsure = () => {
    const pending = { root: scheduler.root, route: scheduler.route };
    resetScheduler();
    if (isResizing()) return;
    ensure(pending);
  };
  const scheduleEnsure = ({ root = false, route = true } = {}) => {
    if (isResizing()) return;
    scheduler.root ||= root;
    scheduler.route ||= route;
    if (scheduler.timeout || scheduler.frame !== null) return;
    if (typeof requestAnimationFrame === "function") {
      scheduler.frame = requestAnimationFrame(flushScheduledEnsure);
      scheduler.timeout = setTimeout(flushScheduledEnsure, 96);
    } else {
      scheduler.timeout = setTimeout(flushScheduledEnsure, 64);
    }
  };
  const observer = new MutationObserver(() => scheduleEnsure({ route: true }));
  rootObserver = new MutationObserver((records) => {
    if (samplingNativeShell || records.length === 0) return;
    scheduleEnsure({ root: true, route: true });
  });
  let resizeTimeout = null;
  const finishResize = () => {
    resizeTimeout = null;
    const state = window[STATE_KEY];
    if (state?.installToken !== installToken || window[DISABLED_KEY]) return;
    state.resizeTimeout = null;
    document.documentElement?.removeAttribute(RESIZING_ATTR);
    ensure();
  };
  const resizeHandler = () => {
    if (window[DISABLED_KEY]) return;
    const root = document.documentElement;
    if (!root) return;
    if (!isResizing()) resetScheduler();
    setAttribute(root, RESIZING_ATTR, "true");
    syncEffectsPausedState(root);
    if (resizeTimeout) clearTimeout(resizeTimeout);
    resizeTimeout = setTimeout(finishResize, 180);
    const state = window[STATE_KEY];
    if (state?.installToken === installToken) state.resizeTimeout = resizeTimeout;
  };

  let mediaQuery = null;
  let mediaHandler = null;
  let motionMediaHandler = null;
  let visibilityHandler = null;
  try {
    mediaQuery = window.matchMedia("(prefers-color-scheme: dark)");
    mediaHandler = () => scheduleEnsure({ root: true, route: true });
  } catch {}
  if (normalizedEffects || normalizedComposition) {
    try {
      motionMediaQuery = window.matchMedia("(prefers-reduced-motion: reduce)");
      motionMediaHandler = () => syncEffectsPausedState();
    } catch {}
    visibilityHandler = () => syncEffectsPausedState();
  }

  window[STATE_KEY] = {
    ensure,
    cleanup,
    observer,
    rootObserver,
    timer: null,
    scheduler,
    resizeHandler,
    resizeTimeout,
    mediaQuery,
    mediaHandler,
    motionMediaQuery,
    motionMediaHandler,
    visibilityHandler,
    artUrl,
    artUrls,
    assetUrls,
    assetSignatures,
    installToken,
    analysis: artAnalysis,
    artMetadata: ART_METADATA,
    composition: normalizedComposition,
    compatibilityDegradations,
    metrics,
    version: VERSION,
    themeId: THEME.id || "custom",
    detectShellMode,
  };
  const firstEnsureStartedAt = now();
  ensure();
  metrics.firstEnsureMs = Number((now() - firstEnsureStartedAt).toFixed(3));
  const previousAssetUrls = Object.values(previous?.assetUrls || {});
  if (!previousAssetUrls.length && previous?.artUrl) previousAssetUrls.push(previous.artUrl);
  for (const url of new Set(previousAssetUrls)) {
    if (!Object.values(assetUrls).includes(url)) URL.revokeObjectURL(url);
  }

  observer.observe(document.documentElement, {
    childList: true,
    subtree: true,
  });
  rootObserver.observe(document.documentElement, {
    attributes: true,
    attributeFilter: ["class", "data-theme", "data-appearance", "data-color-mode", "style"],
  });
  if (document.body) {
    rootObserver.observe(document.body, {
      attributes: true,
      attributeFilter: ["class", "data-theme", "data-appearance", "data-color-mode", "style"],
    });
  }
  const timer = setInterval(() => {
    if (!isResizing()) ensure();
  }, 4000);
  window[STATE_KEY].timer = timer;
  window.addEventListener("resize", resizeHandler, { passive: true });
  if (mediaHandler && mediaQuery) {
    mediaQuery.addEventListener("change", mediaHandler);
  }
  if (motionMediaHandler && motionMediaQuery) {
    motionMediaQuery.addEventListener("change", motionMediaHandler);
  }
  if (visibilityHandler) {
    document.addEventListener("visibilitychange", visibilityHandler);
  }
  const analysisPromise = artAnalysis ? Promise.resolve(null) : analyzeArt();
  window[STATE_KEY].analysisTimer = analysisTimer;
  analysisPromise.then((analysis) => {
    const state = window[STATE_KEY];
    if (!analysis || state?.installToken !== installToken || window[DISABLED_KEY]) return;
    artAnalysis = analysis;
    state.analysis = analysis;
    if (typeof homeHeroKey === "string") {
      analysisCache.set(homeHeroKey, analysis);
      while (analysisCache.size > 8) analysisCache.delete(analysisCache.keys().next().value);
    }
    ensure({ root: true, route: false });
  }).catch(() => {});
  return {
    installed: true,
    version: VERSION,
    themeId: THEME.id || "custom",
    shell: resolvedShell(),
    analysis: artAnalysis,
  };
})(__DREAM_SKIN_CSS_JSON__, __DREAM_SKIN_ART_JSON__, __DREAM_SKIN_THEME_JSON__)
