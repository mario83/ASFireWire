#!/usr/bin/env bash
#
# Copy the Orpheus control-panel bitmaps into the folder ASFW already reads
# (~/Library/Application Support/ASFW/OrpheusVendor).
#
# Accepts the Prism installer disk image, the .pkg inside it, or an
# Orpheus.app (including one already installed under /Applications).

set -euo pipefail

DEST="${HOME}/Library/Application Support/ASFW/OrpheusVendor"
SOURCE=""
MOUNT=""
WORKDIR=""

usage() {
  cat <<EOF
Usage: $(basename "$0") [--dest DIR] [Orpheus.dmg | Orpheus.pkg | Orpheus.app]

Copies the classic panel bitmaps (bmp, gif, png, icns) into:
  ${DEST}

ASFW reads that folder at launch. With no path, an Orpheus.app already
installed in /Applications/Prism Sound is used.

  --dest DIR    Write somewhere else (for example a local checkout of
                ASFW/Resources/OrpheusVendor)
  -h, --help    Show this help
EOF
}

die() {
  echo "error: $*" >&2
  exit 1
}

cleanup() {
  if [[ -n "${MOUNT}" ]]; then
    hdiutil detach "${MOUNT}" -quiet >/dev/null 2>&1 || true
  fi
  if [[ -n "${WORKDIR}" ]]; then
    rm -rf "${WORKDIR}"
  fi
}
trap cleanup EXIT

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --dest)
      [[ $# -ge 2 ]] || die "--dest needs a directory"
      DEST="$2"
      shift 2
      ;;
    --) shift; break ;;
    -*) die "unknown option: $1" ;;
    *)
      [[ -z "${SOURCE}" ]] || die "only one source path"
      SOURCE="$1"
      shift
      ;;
  esac
done

if [[ -z "${SOURCE}" ]]; then
  SOURCE="/Applications/Prism Sound/Orpheus.app"
  [[ -d "${SOURCE}" ]] || die "no Orpheus.app in /Applications/Prism Sound. Pass the installer .dmg."
fi
[[ -e "${SOURCE}" ]] || die "not found: ${SOURCE}"

# Last mount-point in an hdiutil -plist attach, or empty.
mount_point_from_plist() {
  python3 -c '
import plistlib, sys
doc = plistlib.loads(sys.stdin.buffer.read())
for entity in doc.get("system-entities") or []:
    point = entity.get("mount-point")
    if point:
        print(point)
'
}

# Print the Orpheus.app under ROOT, if one is there.
find_app() {
  local root="$1"
  if [[ -d "${root}/Contents/Resources" && "${root}" == *.app ]]; then
    echo "${root}"
    return 0
  fi
  find "${root}" -name 'Orpheus.app' -type d -print -quit 2>/dev/null
}

# Expand one component or distribution package and print an Orpheus.app path.
# Current installers are flat xar packages. Orpheus 1.10 is a bundle whose
# Payload is still a gzip cpio archive, which pkgutil refuses to open.
app_from_pkg() {
  local pkg="$1"
  local expanded="${WORKDIR}/pkg"
  rm -rf "${expanded}"
  mkdir -p "${expanded}"
  if pkgutil --expand-full "${pkg}" "${expanded}" >/dev/null 2>&1; then
    find_app "${expanded}"
    return 0
  fi
  local payload=""
  if [[ -f "${pkg}/Payload" ]]; then
    payload="${pkg}/Payload"
  elif [[ -d "${pkg}" ]]; then
    payload="$(find "${pkg}" -name Payload -type f -print -quit 2>/dev/null || true)"
  fi
  [[ -n "${payload}" ]] || return 0
  (
    cd "${expanded}"
    gzip -dc "${payload}" | cpio -id >/dev/null 2>&1
  )
  find_app "${expanded}"
}

resolve_app() {
  local path="$1"
  local app=""
  local pkg=""

  if [[ "${path}" == *.dmg ]]; then
    local plist
    plist="$(hdiutil attach -nobrowse -readonly -plist "${path}")" || die "could not mount ${path}"
    MOUNT="$(printf '%s' "${plist}" | mount_point_from_plist | tail -n 1)"
    [[ -n "${MOUNT}" ]] || die "mounted ${path} but found no volume"
    path="${MOUNT}"
  fi

  app="$(find_app "${path}")"
  if [[ -n "${app}" ]]; then
    echo "${app}"
    return 0
  fi

  # A distribution package is a directory; a flat package is a file.
  if [[ "${path}" == *.pkg || "${path}" == *.mpkg ]]; then
    app="$(app_from_pkg "${path}")"
    [[ -n "${app}" ]] || die "no Orpheus.app inside ${path}"
    echo "${app}"
    return 0
  fi

  pkg="$(find "${path}" \( -name '*.pkg' -o -name '*.mpkg' \) -print -quit 2>/dev/null || true)"
  [[ -n "${pkg}" ]] || die "no Orpheus.app or installer package in ${1}"
  app="$(app_from_pkg "${pkg}")"
  [[ -n "${app}" ]] || die "no Orpheus.app inside ${pkg}"
  echo "${app}"
}

WORKDIR="$(mktemp -d "${TMPDIR:-/tmp}/orpheus-art.XXXXXX")"
APP="$(resolve_app "${SOURCE}")"
RESOURCES="${APP}/Contents/Resources"
[[ -d "${RESOURCES}" ]] || die "missing ${RESOURCES}"

mkdir -p "${DEST}"
copied=0
shopt -s nullglob
for image in "${RESOURCES}"/*.bmp "${RESOURCES}"/*.gif "${RESOURCES}"/*.png "${RESOURCES}"/*.icns; do
  cp -p "${image}" "${DEST}/"
  copied=$((copied + 1))
done
shopt -u nullglob

[[ "${copied}" -gt 0 ]] || die "no bitmaps in ${RESOURCES}"
[[ -f "${DEST}/background.gif" ]] || die "copied ${copied} files but background.gif is missing; this is not the Orpheus panel"

echo "Copied ${copied} images to ${DEST}"
echo "Restart ASFW. The classic panel reads them from that folder."
