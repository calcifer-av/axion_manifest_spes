# AxionOS for the Redmi Note 11 (spes/spesn)

Local manifest and build scripts for an unofficial AxionOS 2.x build: lineage-23.2, Android 16 QPR2,
`user` build with full GMS. Maintainer: calcifer-av.

The kernel ships SukiSU Nova (KernelSU), SUSFS v2.4.0 and NoMount, with the SukiSU Nova manager preinstalled.

## Sources

| Path | Repository | Branch |
|---|---|---|
| (base) | [AxionAOSP/android](https://github.com/AxionAOSP/android) | `lineage-23.2` |
| `device/xiaomi/spes` | [calcifer-av/android_device_xiaomi_spes](https://github.com/calcifer-av/android_device_xiaomi_spes) | `axion-16` |
| `vendor/xiaomi/spes` | [calcifer-av/android_vendor_xiaomi_spes](https://github.com/calcifer-av/android_vendor_xiaomi_spes) | `axion-16` |
| `hardware/xiaomi` | [calcifer-av/android_hardware_xiaomi](https://github.com/calcifer-av/android_hardware_xiaomi) | `axion-16` |
| `packages/apps/XiaomiParts` | [calcifer-av/android_packages_apps_XiaomiParts](https://github.com/calcifer-av/android_packages_apps_XiaomiParts) | `axion-16` |
| `kernel/xiaomi/spes` | [calcifer-av/axion_kernel_xiaomi_spes](https://github.com/calcifer-av/axion_kernel_xiaomi_spes) | `axion-17` |
| Updates | [calcifer-av/axion_ota_spes](https://github.com/calcifer-av/axion_ota_spes) | `main` |

The device, vendor, hardware and XiaomiParts branches start from
[Shaddowalker-26](https://github.com/Shaddowalker-26)'s Android 16 trees (`sixteen-qpr2-source-kernel` and
`sixteen-local`). The kernel branch is named for Android 17 but builds for both versions.

## Build

You need about 300 GB of free disk for source plus output, and at least 64 GB of RAM (or a large swap).

```sh
mkdir -p /src/axion23 && cd /src/axion23
repo init -u https://github.com/AxionAOSP/android -b lineage-23.2 --git-lfs --depth=1 --no-tags --no-clone-bundle
git clone -b axion-16 https://github.com/calcifer-av/axion_manifest_spes .repo/local_manifests
repo sync -c -j8 --force-sync --no-tags --no-clone-bundle --optimized-fetch
```

Signing keys go in `vendor/lineage-priv/keys` (with `keys.mk`). They are never committed anywhere.
Restore them from your private backup. Use `gk -s` only to create a brand-new key set: phones running a build
signed with other keys reject the update, so the same keys must sign every release.

```sh
source build/envsetup.sh
axion spes user gms
ax -br -j$(nproc)
```

The flashable zip is `out/target/product/spes/axion-<version>-<codename>-<date>-UNOFFICIAL-GMS-spes.zip`.

## Scripts

All default to `TOP=/src/axion23` and write status files and logs to `NOTES=~/axion-notes/a16`.

| Script | What it does |
|---|---|
| `scripts/sync.sh` | `repo init`, clones or updates this repo into `.repo/local_manifests`, syncs, saves a pinned manifest |
| `scripts/config-check.sh` | Runs `axion spes user gms` and checks the product config without compiling |
| `scripts/build.sh` | `axion spes user gms` + `ax -br`; writes `STATUS-build` and `build.log` (ccache optional, see the script) |
| `scripts/verify-build.sh` | Checks the result: user/release-keys, maintainer, OTA and platform signatures, GMS, SukiSU, kernel options |
| `scripts/make-ota-json.sh` | Prints the updater JSON for a release zip |

Run long jobs detached, for example `nohup setsid scripts/build.sh >/dev/null 2>&1 &`.

Keep `out/` between builds: `ax` runs `m installclean`, so only changed modules are rebuilt. Delete `out/`
and build clean after an AxionOS version jump or when errors look like stale outputs.

## Monthly update

1. **Sync.** `scripts/sync.sh` pulls AxionOS and its security patches. Check that the device branch still has its
   own commits on top (`git -C device/xiaomi/spes log --oneline -5`).
2. **Pick up device fixes.** In a full clone of the device repo, `git fetch shaddow` and review
   `git log axion-16..shaddow/sixteen-qpr2-source-kernel`. Cherry-pick what applies, one commit at a time, keeping
   the original author. To move vendor, hardware or XiaomiParts to a newer upstream commit:
   `gh api -X PATCH repos/calcifer-av/<repo>/git/refs/heads/axion-16 -f sha=<commit>`.
3. **Build and check.** `scripts/config-check.sh`, `scripts/build.sh`, then `scripts/verify-build.sh`.
4. **Test on the phone** with the checklist below before publishing.
5. **Release.** Upload the zip to a host with direct downloads (SourceForge, for example). Then, in
   `axion_ota_spes`, write `OTA/GMS/spes.json` with `scripts/make-ota-json.sh <zip> <url>`, add the
   changes to `changelog.md`, and push.

## Test checklist

- Boots and survives a reboot; setup wizard and Google sign-in work
- Calls, SMS, mobile data, VoLTE; SIM detected on both slots
- Wi-Fi, hotspot, Bluetooth audio, GPS; NFC on spesn
- All cameras, video recording, flash; speaker, earpiece, microphones, headset
- Fingerprint enroll and unlock; proximity sensor during calls; auto-brightness
- SukiSU Nova manager shows the kernel as working; SUSFS status
- App lock and AxSandbox; Play Integrity if you use it
- Updater reports no foreign updates; charging, standby drain, thermals overnight

## Credits

AxionAOSP and LineageOS, Shaddowalker-26 and the spes device contributors whose commits are in these trees,
the SukiSU, SUSFS and NoMount authors.
