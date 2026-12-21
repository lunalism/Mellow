#!/bin/sh
# Build Phase "Embed Local Bundled Music" (ADR-057). The ten bundled tracks are prepared outside Git
# (Tools/prepare-bundled-music.sh -> LocalAssets/BundledMusic/) and must match Tools/bundled-music.sha256.
# Release: a missing, extra or mismatched file fails the build, so a Release app never ships without the
# exact approved music. Debug: the same problems are warnings, so a fresh checkout can still build and test.
set -eu

src="${SRCROOT}/LocalAssets/BundledMusic"
dst="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}/BundledMusic"
manifest="${SRCROOT}/Tools/bundled-music.sha256"

strict=0
[ "${CONFIGURATION}" = "Release" ] && strict=1

problem() {
  if [ "$strict" -eq 1 ]; then
    echo "error: Bundled music: $1"
    exit 1
  fi
  echo "warning: Bundled music: $1"
}

rm -rf "${dst}"

[ -f "${manifest}" ] || problem "checksum manifest Tools/bundled-music.sha256 is missing."

if ! ls "${src}"/*.m4a >/dev/null 2>&1; then
  problem "assets are not prepared (run Tools/prepare-bundled-music.sh <masters>); building without them."
  exit 0
fi

expected=$(awk '{ print $2 }' "${manifest}" | sort)
actual=$(cd "${src}" && ls *.m4a | sort)
if [ "${expected}" != "${actual}" ]; then
  problem "the files in LocalAssets/BundledMusic do not match the manifest (missing or extra tracks)."
  exit 0
fi

if ! (cd "${src}" && shasum -a 256 -c --quiet "${manifest}"); then
  problem "checksum mismatch in LocalAssets/BundledMusic."
  exit 0
fi

mkdir -p "${dst}"
cp "${src}"/*.m4a "${dst}/"

if ! (cd "${dst}" && shasum -a 256 -c --quiet "${manifest}"); then
  rm -rf "${dst}"
  problem "checksum mismatch after copying into the app bundle."
fi
