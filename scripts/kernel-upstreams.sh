#!/bin/bash
# List what changed upstream of the spes kernel since the versions it carries. Changes no source files.
# Usage: scripts/kernel-upstreams.sh [kernel-clone]
#   kernel-clone: a full (not shallow) clone of calcifer-av/axion_kernel_xiaomi_spes,
#   default $KERNEL or ~/Projects/axion-spes/kernel. It gets a `shaddow` remote if it has none.
# BRANCH (default axion-16) is the branch compared. Set GITHUB_TOKEN to lift the anonymous API limit.
set -u
K=${1:-${KERNEL:-$HOME/Projects/axion-spes/kernel}}; BRANCH=${BRANCH:-axion-16}
cd "$K" || exit 1
[ -f "$(git rev-parse --git-dir)/shallow" ] && { echo "$K is a shallow clone: run git fetch --unshallow first"; exit 1; }
git fetch -q origin "$BRANCH" || exit 1
REF=origin/$BRANCH
f() { git show "$REF:$1"; }
gh_api() { curl -fsSL ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} "https://api.github.com/$1"; }
py() { python3 -I -c "$1"; }
echo "kernel $REF at $(git rev-parse --short=12 "$REF")"

echo; echo "== Base: Shaddowalker-26/android_kernel_xiaomi_spes prebuilt"
git remote get-url shaddow >/dev/null 2>&1 || git remote add shaddow https://github.com/Shaddowalker-26/android_kernel_xiaomi_spes
git fetch -q shaddow prebuilt
n=$(git rev-list --count "$REF..shaddow/prebuilt")
echo "new commits: $n"
[ "$n" -gt 0 ] && git log --oneline --no-merges -25 "$REF..shaddow/prebuilt" && echo "merge with: git merge shaddow/prebuilt"

echo; echo "== CIP 4.19 long-term branch (security fixes)"
ver=$(f Makefile | awk '/^VERSION =/{v=$3} /^PATCHLEVEL =/{p=$3} /^SUBLEVEL =/{s=$3; print v"."p"."s; exit}')
latest=$(git ls-remote --tags https://git.kernel.org/pub/scm/linux/kernel/git/cip/linux-cip.git 'refs/tags/v4.19.*' \
  | sed -n 's#.*refs/tags/\(v4\.19\.[0-9]*-cip[0-9]*\)$#\1#p' | sort -V | tail -1)
echo "tree: v$ver$(f localversion-cip)   newest CIP release: ${latest:-unknown}"

echo; echo "== SukiSU Nova (KernelSU), builtin branch"
pin=$(f KernelSU/kernel/Makefile | sed -n 's/^KSU_VERSION_FULL *:= .*-\([0-9a-f]\{7,\}\)@builtin$/\1/p')
ksuver=$(f KernelSU/kernel/Makefile | sed -n 's/^KSU_VERSION *:= *\([0-9]*\)$/\1/p')
head=$(git ls-remote https://github.com/SukiSU-Nova/SukiSU-Nova refs/heads/builtin | cut -c1-12)
echo "tree: builtin@${pin:-unpinned} (KSU_VERSION ${ksuver:-unpinned})   upstream builtin@$head"
if [ -n "$pin" ] && [ "${head#"$pin"}" = "$head" ]; then
  gh_api "repos/SukiSU-Nova/SukiSU-Nova/compare/$pin...builtin" | py 'import sys,json
d=json.load(sys.stdin); print("new commits:", d["ahead_by"])
for c in d["commits"][-25:]: print(" ", c["sha"][:9], c["commit"]["message"].splitlines()[0][:90])'
fi
echo "newest release: $(gh_api repos/SukiSU-Nova/SukiSU-Nova/releases/latest | py 'import sys,json; print(json.load(sys.stdin).get("tag_name","?"))')"

echo; echo "== SUSFS"
ours=$(f include/linux/susfs.h | sed -n 's/^#define SUSFS_VERSION "\(.*\)"$/\1/p')
since=$(git log -1 --format=%cI "$REF" -- fs/susfs.c)
gki=$(curl -fsSL https://gitlab.com/simonpunk/susfs4ksu/-/raw/gki-android12-5.10/kernel_patches/include/linux/susfs.h \
  | sed -n 's/^#define SUSFS_VERSION "\(.*\)"$/\1/p')
echo "tree: $ours (imported ${since%T*})   upstream (simonpunk/susfs4ksu gki-android12-5.10): ${gki:-unknown}"
echo "changes to JackA1ltman's 4.19 port since the import:"
gh_api "repos/JackA1ltman/NonGKI_Kernel_Build_2nd/commits?sha=mainline&path=Patches/Patch/susfs_patch_to_4.19.patch&since=$since" | py 'import sys,json
c=json.load(sys.stdin)
for x in c: print(" ", x["sha"][:9], x["commit"]["committer"]["date"][:10], x["commit"]["message"].splitlines()[0][:80])
print("  none") if not c else None'

echo; echo "== NoMount"
nm=$(f fs/nomount/nomount.h | sed -n 's/^#define NOMOUNT_BASE_VERSION "\(.*\)"$/\1/p')
latest=$(git ls-remote --tags https://github.com/maxsteeel/nomount | sed -n 's#.*refs/tags/\(v[0-9.]*\)$#\1#p' | sort -V | tail -1)
echo "tree: base version $nm ($(git log -1 --format=%s "$REF" -- fs/nomount))   newest release: ${latest:-unknown}"
