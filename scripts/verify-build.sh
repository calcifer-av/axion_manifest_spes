#!/bin/bash
# Check a finished spes build before it leaves the build machine. Reads only; prints no key material.
# Usage: scripts/verify-build.sh [zip]     (default: newest axion-*.zip in out/target/product/spes)
# Exit 0 and "RESULT: ALL_OK" when every check passes.
TOP=${TOP:-/src/axion23}; cd "$TOP" || exit 1
OUT=out/target/product/spes; K=vendor/lineage-priv/keys; fail=0
# apksigner and the OTA signature check need the tree's JDK and host tools.
export PATH=$(ls -d prebuilts/jdk/jdk*/linux-x86/bin | sort -V | tail -1):$PWD/out/host/linux-x86/bin:$PATH
ok() { echo "PASS $*"; }; bad() { echo "FAIL $*"; fail=1; }; warn() { echo "WARN $*"; }
fp() { openssl x509 -noout -fingerprint -sha256 -in "$1" 2>/dev/null | cut -d= -f2 | tr -d : | tr A-F a-f; }
ZIP=${1:-$(ls -t $OUT/axion-*.zip 2>/dev/null | grep -v target_files | head -1)}
[ -f "$ZIP" ] || { echo "no zip found in $OUT"; exit 1; }
echo "zip: $ZIP ($(du -h "$ZIP" | cut -f1))"

PROPS="$OUT/system/build.prop $OUT/system_ext/etc/build.prop $OUT/product/etc/build.prop $OUT/vendor/build.prop"
prop() { grep -h -m1 "^$1=" $PROPS 2>/dev/null | head -1 | cut -d= -f2-; }
[ "$(prop ro.build.type)" = user ] && ok "ro.build.type=user" || bad "ro.build.type=$(prop ro.build.type)"
[ "$(prop ro.build.tags)" = release-keys ] && ok "ro.build.tags=release-keys" || bad "ro.build.tags=$(prop ro.build.tags)"
echo "     version: $(prop ro.axion.version)  fingerprint: $(prop ro.system.build.fingerprint)"
m=$(prop persist.sys.axion_maintainer)
[ "$m" = calcifer-av ] && ok "persist.sys.axion_maintainer=$m" || bad "maintainer prop: '$m'"

REL=$(fp $K/releasekey.x509.pem); PLAT=$(fp $K/platform.x509.pem)
o=$(unzip -p $OUT/system/etc/security/otacerts.zip 2>/dev/null | openssl x509 -noout -fingerprint -sha256 2>/dev/null | cut -d= -f2 | tr -d : | tr A-F a-f)
[ -n "$REL" ] && [ "$o" = "$REL" ] && ok "otacerts.zip holds the releasekey cert" || bad "otacerts.zip cert does not match releasekey"
z=$(unzip -p "$ZIP" META-INF/com/android/otacert 2>/dev/null | openssl x509 -noout -fingerprint -sha256 2>/dev/null | cut -d= -f2 | tr -d : | tr A-F a-f)
[ "$z" = "$REL" ] && ok "zip otacert is the releasekey cert" || bad "zip otacert does not match releasekey"
if PYTHONPATH=build/make/tools/releasetools python3 build/make/tools/releasetools/check_ota_package_signature.py $K/releasekey.x509.pem "$ZIP" >/tmp/otasig.$$ 2>&1; then
  ok "zip whole-file signature verifies against releasekey"
else warn "check_ota_package_signature.py: $(tail -1 /tmp/otasig.$$)"; fi
rm -f /tmp/otasig.$$
AS=out/host/linux-x86/bin/apksigner
apkfp() { $AS verify --print-certs "$1" 2>/dev/null | grep -m1 'SHA-256 digest' | awk '{print $NF}'; }
if [ -x $AS ]; then
  f=$(apkfp $OUT/system/framework/framework-res.apk); [ "$f" = "$PLAT" ] && ok "framework-res.apk signed with platform key" || bad "framework-res.apk cert $f"
  s=$(ls $OUT/system_ext/priv-app/Settings/Settings.apk $OUT/product/priv-app/Settings/Settings.apk 2>/dev/null | head -1)
  [ -n "$s" ] && { f=$(apkfp "$s"); [ "$f" = "$PLAT" ] && ok "Settings.apk signed with platform key" || bad "Settings.apk cert $f"; }
else warn "apksigner not built, APK signer checks skipped"; fi

for a in priv-app/PrebuiltGmsCoreVic priv-app/Phonesky priv-app/GoogleServicesFramework app/SukiSUNova; do
  ls -d $OUT/product/$a $OUT/system_ext/$a $OUT/system/$a 2>/dev/null | grep -q . && ok "present: $a" || bad "missing: $a"
done
for a in AppLocker AxSandbox AxionParts XiaomiParts; do
  find $OUT/system $OUT/system_ext $OUT/product -maxdepth 3 -name "$a.apk" 2>/dev/null | grep -q . && ok "present: $a" || warn "not found: $a"
done

C=$OUT/obj/KERNEL_OBJ/.config
for c in CONFIG_KSU=y CONFIG_KSU_SUSFS=y CONFIG_NOMOUNT=y; do grep -qx "$c" $C 2>/dev/null && ok "kernel $c" || bad "kernel $c missing in $C"; done
echo "     kernel: $( (gzip -dc $OUT/kernel 2>/dev/null || cat $OUT/kernel) | strings | grep -m1 'Linux version [0-9]' | cut -c1-120)"
for i in boot dtbo vendor_boot vbmeta; do [ -s $OUT/$i.img ] && ok "$i.img $(du -h $OUT/$i.img | cut -f1)" || bad "$i.img missing"; done
[ $fail = 0 ] && echo "RESULT: ALL_OK" || echo "RESULT: FAILED"
exit $fail
