#!/bin/bash
# No-compile product config check for the AxionOS lineage-23.2 spes user GMS build. Changes no source files.
# Usage: scripts/config-check.sh   (TOP defaults to /src/axion23, NOTES to ~/axion-notes/a16)
# Output: $NOTES/config-check.txt, status $NOTES/STATUS-config
TOP=${TOP:-/src/axion23}; N=${NOTES:-$HOME/axion-notes/a16}; S=$N/STATUS-config; O=$N/config-check.txt
export PATH=$HOME/bin:$PATH
echo RUNNING > $S
cd "$TOP" || { echo FAILED > $S; exit 1; }
{
echo "== local manifests before"; md5sum .repo/local_manifests/*.xml
source build/envsetup.sh > $N/lunch.log 2>&1
axion spes user gms >> $N/lunch.log 2>&1; rc=$?
tail -15 $N/lunch.log
echo "axion exit code: $rc"
echo "== local manifests after (a change means extra repos were fetched)"; md5sum .repo/local_manifests/*.xml
fail=0; [ $rc = 0 ] || fail=1
v() { get_build_var "$1" 2>/dev/null; }
chk() { local got; got=$(v "$1"); if [ "$got" = "$2" ]; then echo "PASS $1 = $got"; else echo "FAIL $1 = '$got' (expected '$2')"; fail=1; fi; }
chk TARGET_PRODUCT lineage_spes
chk TARGET_BUILD_VARIANT user
chk TARGET_DEVICE spes
chk WITH_GMS true
chk TARGET_GAPPS_VARIANT gms
chk AXION_MAINTAINER calcifer-av
chk PRODUCT_DEFAULT_DEV_CERTIFICATE vendor/lineage-priv/keys/releasekey
chk TARGET_KERNEL_SOURCE kernel/xiaomi/spes
echo "TARGET_RELEASE = $(v TARGET_RELEASE)   PLATFORM_VERSION = $(v PLATFORM_VERSION)   LINEAGE_VERSION = $(v LINEAGE_VERSION)"
echo "AXION_PROCESSOR = $(v AXION_PROCESSOR)   TARGET_ENABLE_BLUR = $(v TARGET_ENABLE_BLUR)   TARGET_KERNEL_CONFIG = $(v TARGET_KERNEL_CONFIG)"
pk=$(v PRODUCT_PACKAGES | tr ' ' '\n')
if [ -z "$pk" ]; then echo "FAIL PRODUCT_PACKAGES could not be read"; fail=1; else
  for p in SukiSUNova AppLocker AxSandbox AxionParts XiaomiParts OmniJaws; do
    if echo "$pk" | grep -qx "$p"; then echo "PASS package $p"; else echo "WARN package $p not in PRODUCT_PACKAGES"; fi
  done
  echo "$pk" | grep -qx SukiSUNova || fail=1
  b=$(echo "$pk" | grep -xE 'FullPkgs|CorePkgs|PicoPkgs|TelecommPkgs|PartnerPkgs' | sort -u | tr '\n' ' ')
  if echo "$b" | grep -qw FullPkgs; then echo "PASS GMS bundle: $b"; else echo "FAIL GMS bundle: '$b'"; fail=1; fi
  a=$(find vendor/gms -name 'PrebuiltGmsCore*.apk' -size +100M 2>/dev/null | head -1); [ -n "$a" ] && echo "PASS GmsCore apk present ($a)" || { echo "FAIL GmsCore apk missing (git-lfs?)"; fail=1; }
fi
pr=$(for x in PRODUCT_SYSTEM_PROPERTIES PRODUCT_PRODUCT_PROPERTIES PRODUCT_SYSTEM_EXT_PROPERTIES PRODUCT_SYSTEM_DEFAULT_PROPERTIES PRODUCT_VENDOR_PROPERTIES; do v $x; done | tr ' ' '\n' | grep -iE 'calcifer|axion_cpu|camera_info')
[ -n "$pr" ] && echo "PASS axion props: $(echo $pr)" || echo "WARN axion props not seen in PRODUCT_*_PROPERTIES"
echo "== TARGET_ENABLE_BLUR consumers"; grep -rn "TARGET_ENABLE_BLUR" vendor/lineage device/axion build/make 2>/dev/null | head -5
for d in kernel/xiaomi/spes vendor/xiaomi/spes hardware/xiaomi packages/apps/XiaomiParts vendor/gms vendor/lineage-priv/keys device/xiaomi/spes/prebuilts/SukiSUNova; do
  [ -d "$d" ] && echo "PASS dir $d" || { echo "FAIL dir $d missing"; fail=1; }
done
grep -q 'SUSFS_VERSION "v2.4.0"' kernel/xiaomi/spes/include/linux/susfs.h 2>/dev/null && echo "PASS kernel SUSFS v2.4.0" || echo "WARN SUSFS version not confirmed"
for c in CONFIG_KSU=y CONFIG_KSU_SUSFS=y CONFIG_NOMOUNT=y; do grep -rqx "$c" kernel/xiaomi/spes/arch/arm64/configs/asano.config kernel/xiaomi/spes/arch/arm64/configs/vendor/xiaomi/spes.config 2>/dev/null && echo "PASS kernel $c" || echo "WARN kernel $c not found in asano.config/spes.config"; done
echo "device tree: $(git -C device/xiaomi/spes log -1 --format='%h %s')"
repo manifest -r -o $N/manifest-pinned-prebuild.xml >/dev/null 2>&1 && echo "pinned manifest: $N/manifest-pinned-prebuild.xml"
echo "== disk"; df -h "$TOP" / | tail -2
if [ $fail = 0 ]; then echo "RESULT: ALL_OK"; else echo "RESULT: FAILED"; fi
} > $O 2>&1
if tail -1 $O | grep -qx 'RESULT: ALL_OK'; then echo DONE > $S; else echo FAILED > $S; fi
cat $O
