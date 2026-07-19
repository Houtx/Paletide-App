#!/bin/bash

# Dynamically load one pure image as the active theme.
# Hot-applies when CDP is already open (fast).

set -euo pipefail
. "$(cd "$(dirname "$0")" && pwd -P)/common-macos.sh"

IMAGE=""
HOME_HERO_IMAGE=""
HOME_BACKGROUND_IMAGE=""
TASK_BACKGROUND_IMAGE=""
THEME_NAME=""
FROM_LIBRARY=""
APPLY_NOW="true"
APPEARANCE="auto"
SAFE_AREA="auto"
TASK_MODE="auto"
FOCUS_X=""
FOCUS_Y=""
HOME_HERO_FOCUS_X=""
HOME_HERO_FOCUS_Y=""
HOME_BACKGROUND_FOCUS_X=""
HOME_BACKGROUND_FOCUS_Y=""
TASK_BACKGROUND_FOCUS_X=""
TASK_BACKGROUND_FOCUS_Y=""
HOME_HERO_ZOOM=""
HOME_BACKGROUND_ZOOM=""
TASK_BACKGROUND_ZOOM=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --file) IMAGE="${2:-}"; shift 2 ;;
    --home-hero-file) HOME_HERO_IMAGE="${2:-}"; shift 2 ;;
    --home-background-file) HOME_BACKGROUND_IMAGE="${2:-}"; shift 2 ;;
    --task-background-file) TASK_BACKGROUND_IMAGE="${2:-}"; shift 2 ;;
    --from-library) FROM_LIBRARY="${2:-}"; shift 2 ;;
    --name) THEME_NAME="${2:-}"; shift 2 ;;
    --appearance) APPEARANCE="${2:-}"; shift 2 ;;
    --safe-area) SAFE_AREA="${2:-}"; shift 2 ;;
    --task-mode) TASK_MODE="${2:-}"; shift 2 ;;
    --focus-x) FOCUS_X="${2:-}"; shift 2 ;;
    --focus-y) FOCUS_Y="${2:-}"; shift 2 ;;
    --home-hero-focus-x) HOME_HERO_FOCUS_X="${2:-}"; shift 2 ;;
    --home-hero-focus-y) HOME_HERO_FOCUS_Y="${2:-}"; shift 2 ;;
    --home-background-focus-x) HOME_BACKGROUND_FOCUS_X="${2:-}"; shift 2 ;;
    --home-background-focus-y) HOME_BACKGROUND_FOCUS_Y="${2:-}"; shift 2 ;;
    --task-background-focus-x) TASK_BACKGROUND_FOCUS_X="${2:-}"; shift 2 ;;
    --task-background-focus-y) TASK_BACKGROUND_FOCUS_Y="${2:-}"; shift 2 ;;
    --home-hero-zoom)
      [ "$#" -ge 2 ] && [ -n "${2:-}" ] || fail "Missing value for --home-hero-zoom."
      HOME_HERO_ZOOM="$2"; shift 2 ;;
    --home-background-zoom)
      [ "$#" -ge 2 ] && [ -n "${2:-}" ] || fail "Missing value for --home-background-zoom."
      HOME_BACKGROUND_ZOOM="$2"; shift 2 ;;
    --task-background-zoom)
      [ "$#" -ge 2 ] && [ -n "${2:-}" ] || fail "Missing value for --task-background-zoom."
      TASK_BACKGROUND_ZOOM="$2"; shift 2 ;;
    --no-apply) APPLY_NOW="false"; shift ;;
    *) fail "Unknown argument: $1" ;;
  esac
done

case "$APPEARANCE" in auto|light|dark) ;; *) fail "Invalid appearance: $APPEARANCE" ;; esac
case "$SAFE_AREA" in auto|left|right|center|none) ;; *) fail "Invalid safe area: $SAFE_AREA" ;; esac
case "$TASK_MODE" in auto|ambient|banner|off) ;; *) fail "Invalid task mode: $TASK_MODE" ;; esac

[ -z "$HOME_HERO_ZOOM" ] || [ -n "$HOME_HERO_IMAGE" ] \
  || fail "--home-hero-zoom requires --home-hero-file."
[ -z "$HOME_BACKGROUND_ZOOM" ] || [ -n "$HOME_BACKGROUND_IMAGE" ] \
  || fail "--home-background-zoom requires --home-background-file."
[ -z "$TASK_BACKGROUND_ZOOM" ] || [ -n "$TASK_BACKGROUND_IMAGE" ] \
  || fail "--task-background-zoom requires --task-background-file."

ensure_state_root
require_valid_license
IMAGES_DIR="$STATE_ROOT/images"
THEMES_ROOT="$STATE_ROOT/themes"
/bin/mkdir -p "$IMAGES_DIR" "$THEMES_ROOT"

if [ -n "$FROM_LIBRARY" ]; then
  [ "$(/usr/bin/basename "$FROM_LIBRARY")" = "$FROM_LIBRARY" ] \
    || fail "Library image must be a filename, not a path."
  case "$FROM_LIBRARY" in
    *$'\n'*|*$'\r'*|*'|'*|*'"'*|*'\'*) fail "Unsafe library image filename." ;;
  esac
  IMAGE="$IMAGES_DIR/$FROM_LIBRARY"
fi

LAYERED="false"
if [ -n "$HOME_HERO_IMAGE$HOME_BACKGROUND_IMAGE$TASK_BACKGROUND_IMAGE" ]; then
  LAYERED="true"
  [ -z "$FROM_LIBRARY" ] || fail "Library image mode cannot be combined with layered --*-file options."
  [ -n "$HOME_HERO_IMAGE" ] && [ -n "$HOME_BACKGROUND_IMAGE" ] && [ -n "$TASK_BACKGROUND_IMAGE" ] \
    || fail "Layered themes require --home-hero-file, --home-background-file, and --task-background-file."
  [ -z "$IMAGE" ] || [ "$IMAGE" = "$HOME_BACKGROUND_IMAGE" ] \
    || fail "When combined with layered images, --file must match --home-background-file."
else
  [ -n "$IMAGE" ] || fail "Pass --file <image> or all three layered --*-file options."
fi

validate_source_image() {
  local source="$1"
  [ -f "$source" ] || fail "Image not found: $source"
  case "$source" in
    *.png|*.PNG|*.jpg|*.JPG|*.jpeg|*.JPEG|*.webp|*.WEBP|*.heic|*.HEIC|*.tif|*.tiff|*.TIF|*.TIFF) ;;
    *) fail "Unsupported image type: $source" ;;
  esac
  local source_bytes
  source_bytes="$(/usr/bin/stat -f '%z' "$source")"
  [ "$source_bytes" -le 52428800 ] || fail "Image larger than 50 MB: $source"
}

if [ "$LAYERED" = "true" ]; then
  validate_source_image "$HOME_HERO_IMAGE"
  validate_source_image "$HOME_BACKGROUND_IMAGE"
  validate_source_image "$TASK_BACKGROUND_IMAGE"
else
  validate_source_image "$IMAGE"
fi

if [ -z "$THEME_NAME" ]; then
  name_source="$IMAGE"
  [ "$LAYERED" = "true" ] && name_source="$HOME_BACKGROUND_IMAGE"
  base="$(/usr/bin/basename "$name_source")"
  THEME_NAME="${base%.*}"
fi
[ -n "$THEME_NAME" ] || THEME_NAME="我的主题"

theme_id="custom-$(/bin/date '+%Y%m%d%H%M%S')-$$"

progress() {
  printf '%s\n' "$*" >&2
  notify_user "$*"
}

progress "Loading image..."

# Fast Node for write-theme (avoid full codesign when possible)
ensure_node_runtime

stage="$(/usr/bin/mktemp -d "$STATE_ROOT/.theme-import.XXXXXX")"
cleanup_stage() { /bin/rm -rf "$stage"; }
trap cleanup_stage EXIT

prepare_image() {
  local source="$1"
  local image_name="$2"
  local temporary="$stage/.${image_name}.tmp.jpg"
  local prepared="$stage/$image_name"
  local ext
  ext="$(printf '%s' "$source" | /usr/bin/tr '[:upper:]' '[:lower:]')"
  case "$ext" in
    *.jpg|*.jpeg) /bin/cp -f "$source" "$temporary" ;;
    *)
      /usr/bin/sips -s format jpeg -s formatOptions 82 -Z 2400 "$source" --out "$temporary" >/dev/null \
        || fail "Could not convert image. Use PNG/JPEG/HEIC/TIFF/WebP."
      ;;
  esac
  [ -s "$temporary" ] || fail "Converted image is empty: $source"
  local prepared_bytes
  prepared_bytes="$(/usr/bin/stat -f '%z' "$temporary")"
  [ "$prepared_bytes" -le 16777216 ] || fail "Prepared image larger than 16 MB: $source"
  /bin/chmod 600 "$temporary"
  /bin/mv -f "$temporary" "$prepared"
}

if [ "$LAYERED" = "true" ]; then
  prepare_image "$HOME_HERO_IMAGE" "home-hero.jpg"
  prepare_image "$HOME_BACKGROUND_IMAGE" "home-background.jpg"
  prepare_image "$TASK_BACKGROUND_IMAGE" "task-background.jpg"
  image_name="home-background.jpg"
else
  prepare_image "$IMAGE" "background.jpg"
  image_name="background.jpg"
fi

PREPARED_TOTAL_BYTES=0
for prepared in "$stage/"*.jpg; do
  [ -f "$prepared" ] || continue
  PREPARED_TOTAL_BYTES=$((PREPARED_TOTAL_BYTES + $(/usr/bin/stat -f '%z' "$prepared")))
done
[ "$PREPARED_TOTAL_BYTES" -le 33554432 ] || fail "Prepared theme images are larger than 32 MB in total."

theme_args=(
  custom
  --output-dir "$stage"
  --id "$theme_id"
  --image "$image_name"
  --name "$THEME_NAME"
  --tagline "Make something wonderful."
  --quote "MAKE SOMETHING WONDERFUL"
  --appearance "$APPEARANCE"
  --safe-area "$SAFE_AREA"
  --task-mode "$TASK_MODE"
)
[ -n "$FOCUS_X" ] && theme_args+=(--focus-x "$FOCUS_X")
[ -n "$FOCUS_Y" ] && theme_args+=(--focus-y "$FOCUS_Y")
if [ "$LAYERED" = "true" ]; then
  theme_args+=(
    --home-hero-image "home-hero.jpg"
    --home-background-image "home-background.jpg"
    --task-background-image "task-background.jpg"
  )
  [ -n "$HOME_HERO_FOCUS_X" ] && theme_args+=(--home-hero-focus-x "$HOME_HERO_FOCUS_X")
  [ -n "$HOME_HERO_FOCUS_Y" ] && theme_args+=(--home-hero-focus-y "$HOME_HERO_FOCUS_Y")
  [ -n "$HOME_BACKGROUND_FOCUS_X" ] && theme_args+=(--home-background-focus-x "$HOME_BACKGROUND_FOCUS_X")
  [ -n "$HOME_BACKGROUND_FOCUS_Y" ] && theme_args+=(--home-background-focus-y "$HOME_BACKGROUND_FOCUS_Y")
  [ -n "$TASK_BACKGROUND_FOCUS_X" ] && theme_args+=(--task-background-focus-x "$TASK_BACKGROUND_FOCUS_X")
  [ -n "$TASK_BACKGROUND_FOCUS_Y" ] && theme_args+=(--task-background-focus-y "$TASK_BACKGROUND_FOCUS_Y")
  [ -n "$HOME_HERO_ZOOM" ] && theme_args+=(--home-hero-zoom "$HOME_HERO_ZOOM")
  [ -n "$HOME_BACKGROUND_ZOOM" ] && theme_args+=(--home-background-zoom "$HOME_BACKGROUND_ZOOM")
  [ -n "$TASK_BACKGROUND_ZOOM" ] && theme_args+=(--task-background-zoom "$TASK_BACKGROUND_ZOOM")
fi
"$NODE" "$SCRIPT_DIR/write-theme.mjs" "${theme_args[@]}" >/dev/null

# Validate the complete staged pair before publishing either the saved theme or
# the active theme. A corrupt image must never replace a working skin.
"$NODE" "$INJECTOR" --check-payload --theme-dir "$stage" >/dev/null \
  || fail "The selected image could not be used as a theme."

lib_dir="$THEMES_ROOT/$theme_id"
[ ! -e "$lib_dir" ] || fail "Theme id already exists: $theme_id"
/bin/chmod 700 "$stage"
/bin/chmod 600 "$stage/"*
/bin/mv "$stage" "$lib_dir"
trap - EXIT

archive_source_image() {
  local source="$1"
  local role="$2"
  local src_dir
  src_dir="$(cd "$(dirname "$source")" && pwd -P)"
  local img_dir
  img_dir="$(cd "$IMAGES_DIR" && pwd -P)"
  if [ "$src_dir/$(/usr/bin/basename "$source")" != "$img_dir/$(/usr/bin/basename "$source")" ]; then
    local destination="$IMAGES_DIR/$(/usr/bin/basename "$source")"
    [ "$LAYERED" = "true" ] && destination="$IMAGES_DIR/${theme_id}-${role}-$(/usr/bin/basename "$source")"
    /bin/cp -f "$source" "$destination" 2>/dev/null || true
  fi
}
if [ "$LAYERED" = "true" ]; then
  archive_source_image "$HOME_HERO_IMAGE" "home-hero"
  archive_source_image "$HOME_BACKGROUND_IMAGE" "home-background"
  archive_source_image "$TASK_BACKGROUND_IMAGE" "task-background"
else
  archive_source_image "$IMAGE" "background"
fi

if [ "$APPLY_NOW" != "true" ]; then
  progress "Ready: ${THEME_NAME} (not applied)"
  exit 0
fi

exec "$SCRIPT_DIR/switch-theme-macos.sh" --id "$theme_id"
