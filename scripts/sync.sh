#!/bin/bash
# Sync (or re-sync) the AxionOS lineage-23.2 tree for spes with this repo as the local manifest.
# Usage: scripts/sync.sh            TOP defaults to /src/axion23, notes to ~/axion-notes/a16
# Safe to re-run: repo keeps local commits on top-of-branch checkouts; it refuses to touch dirty projects.
set -u
TOP=${TOP:-/src/axion23}; N=${NOTES:-$HOME/axion-notes/a16}; L=$N/sync.log
MANIFEST_URL=${MANIFEST_URL:-https://github.com/calcifer-av/axion_manifest_spes}
MANIFEST_BRANCH=${MANIFEST_BRANCH:-axion-16}
export PATH=$HOME/bin:$PATH
mkdir -p "$N" "$TOP"
st() { echo "$*" > "$N/STATUS-sync"; echo "=== $(date -u +%FT%TZ) $*" >> "$L"; }
: > "$L"
st INIT
cd "$TOP" || { st INIT_FAILED; exit 1; }
LFS=""; git lfs version >/dev/null 2>&1 && LFS=--git-lfs
repo init -u https://github.com/AxionAOSP/android -b lineage-23.2 $LFS --depth=1 --no-tags --no-clone-bundle < /dev/null >> "$L" 2>&1 \
  || { st INIT_FAILED; exit 1; }

LM=.repo/local_manifests
if [ -d "$LM/.git" ]; then
  git -C "$LM" pull -q --ff-only >> "$L" 2>&1 || { st "MANIFEST_PULL_FAILED"; exit 1; }
else
  if [ -d "$LM" ] && [ -n "$(ls -A "$LM")" ]; then
    mv "$LM" "$LM.old-$(date -u +%Y%m%dT%H%M%SZ)"   # keep whatever was there
  fi
  git clone -q -b "$MANIFEST_BRANCH" "$MANIFEST_URL" "$LM" >> "$L" 2>&1 || { st "MANIFEST_CLONE_FAILED"; exit 1; }
fi
echo "local manifest: $(git -C "$LM" log -1 --format='%h %s')" >> "$L"

st SYNCING
S="repo sync -c --no-tags --no-clone-bundle --optimized-fetch --force-sync"
$S -j8 >> "$L" 2>&1 || $S -j4 >> "$L" 2>&1 || { st "SYNC_FAILED (see $L)"; exit 2; }
repo manifest -r -o "$N/manifest-pinned-$(date -u +%Y%m%dT%H%MZ).xml" >> "$L" 2>&1
st "DONE $(df -h "$TOP" | tail -1 | awk '{print $4" free"}')"
