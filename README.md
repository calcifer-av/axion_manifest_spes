# AxionOS for the Redmi Note 11 (spes/spesn)

Local manifest and build scripts for an unofficial AxionOS 2.x build: lineage-23.2, Android 16 QPR2,
`user` build with full GMS. Maintainer: calcifer-av.

The kernel ships SukiSU Nova (KernelSU), SUSFS v2.4.0 and NoMount. The SukiSU Nova manager is not preinstalled:
install it from SukiSU Nova's releases.

## Sources

| Path | Repository | Branch |
|---|---|---|
| (base) | [AxionAOSP/android](https://github.com/AxionAOSP/android) | `lineage-23.2` |
| `device/xiaomi/spes` | [calcifer-av/android_device_xiaomi_spes](https://github.com/calcifer-av/android_device_xiaomi_spes) | `axion-16` |
| `vendor/xiaomi/spes` | [calcifer-av/android_vendor_xiaomi_spes](https://github.com/calcifer-av/android_vendor_xiaomi_spes) | `axion-16` |
| `hardware/xiaomi` | [calcifer-av/android_hardware_xiaomi](https://github.com/calcifer-av/android_hardware_xiaomi) | `axion-16` |
| `packages/apps/XiaomiParts` | [calcifer-av/android_packages_apps_XiaomiParts](https://github.com/calcifer-av/android_packages_apps_XiaomiParts) | `axion-16` |
| `kernel/xiaomi/spes` | [calcifer-av/axion_kernel_xiaomi_spes](https://github.com/calcifer-av/axion_kernel_xiaomi_spes) | `axion-16` |
| Updates | [calcifer-av/axion_ota_spes](https://github.com/calcifer-av/axion_ota_spes) | `main` |

The device, vendor, hardware and XiaomiParts branches start from
[Shaddowalker-26](https://github.com/Shaddowalker-26)'s Android 16 trees (`sixteen-qpr2-source-kernel` and
`sixteen-local`). The kernel is described under [Kernel](#kernel).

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

Back the keys up before the first release, and again whenever they change: run `scripts/backup-keys.sh`
interactively on the build machine, then keep the encrypted file in two places off it and the passphrase in a
password manager. Restore with `gpg -d axion-keys-<date>.tar.gpg | tar -x -C vendor` from the top of the tree.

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
| `scripts/backup-keys.sh` | Encrypts `vendor/lineage-priv` with a passphrase you type and checks the result (run with `ssh -t`) |
| `scripts/kernel-upstreams.sh` | Lists upstream changes to the kernel base, CIP, SukiSU Nova, SUSFS and NoMount (run on a full kernel clone) |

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
   For the kernel, follow [Kernel](#kernel).
3. **Build and check.** `scripts/config-check.sh`, `scripts/build.sh`, then `scripts/verify-build.sh`.
4. **Test on the phone** with the checklist below before publishing.
5. **Release.** Upload the zip to a host with direct downloads. GitHub release assets must be under 2 GiB and
   the GMS zip is about 1.9 GiB, so check its size every month and move to another host, such as SourceForge,
   before it reaches the limit. Then, in
   `axion_ota_spes`, write `OTA/GMS/spes.json` with `scripts/make-ota-json.sh <zip> <url>`, add the
   changes to `changelog.md`, and push.

## Kernel

`kernel/xiaomi/spes` is Linux 4.19 from [Shaddowalker-26's spes kernel](https://github.com/Shaddowalker-26/android_kernel_xiaomi_spes)
(`prebuilt` branch). It merges the [CIP](https://www.cip-project.org/) 4.19 long-term branch, which carries security
fixes now that kernel.org no longer updates 4.19. On top of it:

| Layer | Source | In the tree |
|---|---|---|
| NoMount | [maxsteeel/nomount](https://github.com/maxsteeel/nomount) | 2.2.0 |
| Manual KernelSU hooks | BakaSU manual integration guide | |
| KernelSU | [SukiSU-Nova](https://github.com/SukiSU-Nova/SukiSU-Nova) `builtin` branch | 4bec532d, `KSU_VERSION` 30691 |
| SUSFS | [simonpunk/susfs4ksu](https://gitlab.com/simonpunk/susfs4ksu) through [JackA1ltman's 4.19 port](https://github.com/JackA1ltman/NonGKI_Kernel_Build_2nd) | v2.4.0 |

The manifest syncs the kernel with depth 1, so keep a full clone for maintenance
(`git clone -b axion-16 https://github.com/calcifer-av/axion_kernel_xiaomi_spes`).
`scripts/kernel-upstreams.sh <clone>` lists what changed upstream since the versions in the tree.

- **Base and security fixes, every month.** `git merge shaddow/prebuilt`, never a rebase: the branch is public, and
  the source of every released kernel has to stay reachable. If the base stops moving, merge the newest CIP tag
  (`v4.19.325-cipNNN` from `https://git.kernel.org/pub/scm/linux/kernel/git/cip/linux-cip.git`) directly.
  Qualcomm driver fixes are not part of CIP: from Qualcomm's monthly security bulletins, pick only critical fixes
  for drivers this phone uses.
- **Root features, only when needed.** Update SukiSU Nova, SUSFS or NoMount for a fix you need, one of them per
  release, as one commit that names the upstream commit or version.
  - SukiSU Nova: re-import `KernelSU/` from the `builtin` branch, keep the 4.19 build fixes, and update the pinned
    `KSU_VERSION` and `KSU_VERSION_FULL` in `KernelSU/kernel/Makefile` (the comment there gives the formula).
    Name the manager version that matches the kernel in the changelog.
  - SUSFS: the SUSFS module on the phone has to match the kernel; say so in the changelog.
  - NoMount: keep `NOMOUNT_COMMITS` in `fs/nomount/Makefile` pinned, like `KSU_VERSION`.
- **Test before release.** Build just the boot images with `m bootimage vendorbootimage dtboimage`, then try the
  kernel with `fastboot boot out/target/product/spes/boot.img`: it runs once, and a reboot returns to the
  installed kernel. Look for KernelSU, susfs and NoMount in `dmesg` (`/proc/config.gz` does not list them), then go
  through the test checklist.
- **Keep a way back.** Keep the previous release's `boot.img`, `dtbo.img` and `vendor_boot.img`; flashing them
  undoes a bad kernel.
- **Tag every release.** Tag the kernel commit with the zip's date, for example
  `git tag axion-2.9-20261220 && git push origin axion-2.9-20261220`, so the exact source of every published
  kernel stays available, as the GPL requires.

## Test checklist

- Boots and survives a reboot; setup wizard and Google sign-in work
- Calls, SMS, mobile data, VoLTE; SIM detected on both slots
- Wi-Fi, hotspot, Bluetooth audio, GPS; NFC on spesn
- All cameras, video recording, flash; speaker, earpiece, microphones, headset
- Fingerprint and face unlock, enroll and unlock; proximity sensor during calls; auto-brightness
- SukiSU Nova manager, installed from its releases, shows the kernel as working; SUSFS status
- App lock and AxSandbox; Play Integrity if you use it
- Updater reports no foreign updates; charging, standby drain, thermals overnight

## Credits

AxionAOSP and LineageOS, Shaddowalker-26 and the spes device contributors whose commits are in these trees,
the SukiSU, SUSFS and NoMount authors.
