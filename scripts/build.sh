#!/bin/bash
# AxionOS spes user GMS build: `axion spes user gms` then `ax -br` (installclean + brunch).
# Usage: scripts/build.sh            (run detached: nohup setsid scripts/build.sh >/dev/null 2>&1 &)
# Status: $NOTES/STATUS-build (BUILDING/DONE/FAILED), log: $NOTES/build.log (the previous log is archived).
# ccache is off by default. Turning it on (USE_CCACHE=1, cache in /src/ccache) changes every C/C++ command line,
# so the next build recompiles all native code: only enable it together with a fresh out/.
TOP=${TOP:-/src/axion23}; N=${NOTES:-$HOME/axion-notes/a16}; S=$N/STATUS-build; L=$N/build.log
VARIANT=${VARIANT:-user}; GAPPS=${GAPPS:-gms}
export PATH=$HOME/bin:$PATH
mkdir -p "$N/archive"
[ -s "$L" ] && cp -p "$L" "$N/archive/build-$(cat "$N/build.start" 2>/dev/null || date -u +%FT%TZ).log"
cd "$TOP" || { echo FAILED > "$S"; exit 1; }
[ -s vendor/lineage-priv/keys/releasekey.pk8 ] || { echo "no release keys in vendor/lineage-priv/keys" > "$L"; echo FAILED > "$S"; exit 1; }
echo BUILDING > "$S"; date -u +%FT%TZ > "$N/build.start"
( while [ "$(cat "$S")" = BUILDING ]; do a=$(df --output=avail -BG "$TOP" | tail -1 | tr -dc 0-9); [ -n "$a" ] && [ "$a" -lt 40 ] && echo "$(date -u +%T) only ${a}G free" >> "$N/disk-warning"; sleep 300; done ) &
export USE_CCACHE=${USE_CCACHE:-0}
if [ "$USE_CCACHE" = 1 ] && command -v ccache >/dev/null; then
  export CCACHE_EXEC=$(command -v ccache) CCACHE_DIR=${CCACHE_DIR:-/src/ccache}
  mkdir -p "$CCACHE_DIR" && ccache -M "${CCACHE_SIZE:-100G}" >/dev/null
else
  export USE_CCACHE=0; unset CCACHE_EXEC
fi
source build/envsetup.sh > "$L" 2>&1
if axion spes "$VARIANT" "$GAPPS" >> "$L" 2>&1 && ax -br -j"$(nproc)" >> "$L" 2>&1; then echo DONE > "$S"; else echo FAILED > "$S"; fi
date -u +%FT%TZ > "$N/build.end"
