---
name: paletide
description: Install, customize, launch, verify, repair, update, or restore Paletide on macOS. Use when a user wants to turn a personal image into one continuous full-window Codex wallpaper with adaptive readability layers while preserving the native interface, or needs safe CDP theme troubleshooting and rollback.
compatibility: macOS, official Codex Desktop app, signed bundled Node.js 20 or newer
---

# Paletide

This file is an optional Codex capability entry. The delivery is a complete standalone project; users do not need to install it as a Skill.

## Workflow

1. Run `Install Paletide.command` from the complete project folder.
2. Run `Customize Paletide.command`, choose an image in Finder, and enter a theme name.
3. Verify the live result with `Verify Paletide.command`. A pass requires a versioned theme style, valid shell mode and artwork, a visible native sidebar and main surface, no horizontal overflow, and—on the home route—a continuous wallpaper with live native heading and controls exposed by the current Codex version. The composer and suggestion cards remain route-dependent soft checks.
4. Restore the official appearance with `Restore Paletide.command`.

## Guardrails

- Never modify the official `.app`, `app.asar`, or its code signature.
- Use the official Codex app's signed Node.js runtime only after validating its signature, Team ID, architecture, and minimum version.
- Bind CDP to loopback, verify that the listener belongs to Codex, and reject non-Codex renderer targets.
- Preserve all native cards, navigation, project selectors, task content, composer controls, and keyboard focus.
- Theme images must be UI-free wallpapers. Paint one 16:9 image continuously across the window; keep home expressive and task routes quieter. `appearance: auto` follows Codex/native or system appearance rather than image brightness.
- macOS must not add a full-window decoration DOM. Remove any legacy decoration during upgrade; if one is briefly retained for compatibility, it must remain `pointer-events: none`.
- Require explicit authorization before restarting an already-running Codex instance.
- Stop an injector only when its recorded PID, executable, command line, and start time all match.
- Preserve the legacy `dream-skin-*` script/CSS names, `CodexDreamSkinStudio`
  data location, `data-dream-*` DOM namespace, and `preset-romantic-rose` ID;
  they exist only for in-place upgrades and are not the Paletide brand.

## Key resources

- `README.md`: user installation and customization guide.
- `scripts/injector.mjs`: CDP connection, injection, removal, verification, and screenshots.
- `assets/dream-skin.css`: live native interface styling (legacy compatibility filename).
- `assets/renderer-inject.js`: idempotent DOM integration and cleanup.
- `scripts/doctor-macos.sh`: signed-runtime, payload, and optional live-session self-check.
- `references/qa-inventory.md`: release and visual acceptance criteria.
