#!/bin/zsh
# Prepares Mellow's bundled background music (ADR-057) from the owner's WAV masters.
#
#   Tools/prepare-bundled-music.sh <masters-folder>
#
# Writes AAC-LC M4A files (48 kHz, stereo, 192 kbps, full duration) named by their stable track IDs into
# LocalAssets/BundledMusic/ (ignored by Git). The masters are only read, never modified. No metadata is copied
# from the masters (afconvert writes audio only); the script fails if a private provenance marker survives.
# The app build copies LocalAssets/BundledMusic/*.m4a into the bundle when present (Run Script phase
# "Embed Local Bundled Music", Tools/embed-bundled-music.sh) only when every file matches Tools/bundled-music.sha256;
# a Release build fails on a missing, extra or mismatched track, a Debug build warns and shows the tracks as unavailable.
# afconvert output is not guaranteed to be byte-identical across runs: after regenerating, the manifest must be
# updated deliberately in its own reviewed commit (this script never rewrites it).
set -euo pipefail

masters=${1:?usage: Tools/prepare-bundled-music.sh <masters-folder>}
root=${0:A:h:h}
out=$root/LocalAssets/BundledMusic
mkdir -p "$out"

typeset -A tracks
tracks=(
  a-little-moment "A Little Moment.wav"
  morning-light "Morning Light.wav"
  little-steps "Little Steps.wav"
  home-again "Home Again.wav"
  sunday-walk "Sunday Walk.wav"
  where-the-sky-ends "Where the Sky Ends.wav"
  first-train "First Train.wav"
  slow-morning "Slow Morning.wav"
  window-seat "Window Seat.wav"
  table-for-two "Table for Two.wav"
)

for id file in ${(kv)tracks}; do
  src="$masters/$file"
  [[ -f $src ]] || { print -u2 "missing master: $file"; exit 1; }
  dst="$out/$id.m4a"
  tmp="$out/.$id.tmp.m4a"
  rm -f "$tmp"
  afconvert -f m4af -d aac@48000 -b 192000 -c 2 -q 127 -s 0 "$src" "$tmp"
  if strings -n 8 "$tmp" | grep -qiE 'suno|c2pa|jumb'; then
    rm -f "$tmp"
    print -u2 "private metadata survived conversion: $id"
    exit 1
  fi
  mv -f "$tmp" "$dst"
  print "$id.m4a $(stat -f %z "$dst") bytes"
done
