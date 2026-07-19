#!/bin/bash

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd -P)"
FFMPEG="${FFMPEG:-/opt/homebrew/bin/ffmpeg}"
[ -x "$FFMPEG" ] || {
  printf 'ffmpeg is required to derive reviewed theme assets.\n' >&2
  exit 1
}

derive_theme() {
  local source="$1"
  local preset="$2"
  local hero_crop_y="$3"
  local output="$ROOT/presets/$preset"

  /bin/mkdir -p "$output"

  "$FFMPEG" -hide_banner -loglevel error -y -i "$source" \
    -vf 'scale=1920:1200:force_original_aspect_ratio=increase,crop=1920:1200' \
    -frames:v 1 -q:v 3 "$output/background.jpg"

  "$FFMPEG" -hide_banner -loglevel error -y -i "$source" \
    -vf 'scale=1920:1200:force_original_aspect_ratio=increase,crop=1920:1200,eq=saturation=0.82:brightness=0.015:contrast=0.92,gblur=sigma=0.8' \
    -frames:v 1 -q:v 3 "$output/task-background.jpg"

  "$FFMPEG" -hide_banner -loglevel error -y -i "$source" \
    -vf "scale=2400:-2,crop=2400:600:(iw-ow)/2:(ih-oh)*$hero_crop_y" \
    -frames:v 1 -q:v 3 "$output/home-hero.jpg"
}

derive_theme "$ROOT/references/generated/cloud-otter/master.png" \
  preset-romantic-rose 0.65
derive_theme "$ROOT/references/generated/orbit-harbor/master.png" \
  preset-midnight-aurora 0.55
derive_theme "$ROOT/references/generated/ring-tide/master.png" \
  preset-sakura-dawn 0.42
derive_theme "$ROOT/references/generated/mist-pine-valley/master.png" \
  preset-amber-dusk 0.12
derive_theme "$ROOT/references/generated/luminous-abyss/master.png" \
  preset-forest-mist 0.28
derive_theme "$ROOT/references/generated/paper-atelier/master.png" \
  preset-cyber-neon 0.30

printf 'Derived six reviewed three-layer theme packs.\n'
