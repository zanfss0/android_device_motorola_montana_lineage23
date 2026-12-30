# LineageOS 23.2 for the Moto G5S (montana)

Device tree for building LineageOS 23.2 (Android 16) for the Motorola Moto G5S.

> [!WARNING]
> **This branch has not been built into a full ROM or tested on a phone yet.**
> Only parts of it were checked, see [Status](#status). Only use it if you know
> how to recover your device.

## About this tree

| | |
|---|---|
| Device | Moto G5S (`montana`), not the G5S Plus (`sanders`) |
| SoC / GPU | Qualcomm MSM8937 (Snapdragon 430) / Adreno 505 |
| Kernel | 4.9.337 with eBPF backports (LineageOS 18.1 used 3.18) |
| Partitions | Retrofitted dynamic partitions: `system` and `oem` are combined into `super` |
| HALs | Treble, using `hardware/qcom-caf/msm8953` |
| SELinux | Enforcing |
| Proprietary blobs | Stock RETBR firmware (OPPS28.65-37-7-11) and `deen_sprout`, with common blobs from the `sanders` tree |

This repository is based on
[JarlPenguin/android_device_motorola_montana](https://github.com/JarlPenguin/android_device_motorola_montana).
The `lineage-23.2` branch continues the
[LineageOS 22.2 tree](https://github.com/zanfss0/android_device_motorola_montana_lineage22), which starts from the
official LineageOS `lineage-18.1` branch (commit `a81d123`). It also includes the files it needs from
`android_device_motorola_msm8937-common`, so no separate common tree is required.

**AI disclosure:** Anthropic's Claude Opus 5.6 was used to build this new
LineageOS 23.2 tree.

## Status

| Check | Result |
|---|---|
| Main and recovery kernels | Compile (12.4 MiB and 7.3 MiB) |
| `boot.img` layout | Same bytes as the LineageOS 22.2 tool, same device tree table layout as the stock `boot.img` |
| SELinux policy | Compiles against Android 16 with all `neverallow` rules, `user` and `userdebug` |
| Proprietary blobs | Downloaded, verified and extracted |
| Full ROM build | **Not done yet** |
| Boot and hardware | **Not tested** |

LineageOS 23 removed the separate `dt.img` and recovery kernel support that this
phone needs, so `bootimg/` in this tree builds both images.

## Supported models

One build covers every model. All of them share the `montana` codename, and the
tree adapts to the model reported by the bootloader.

| Model | NFC |
|---|---|
| XT1792 | Off |
| XT1793 | On |
| XT1794 | On |
| XT1795 | Off |
| XT1797 | On |
| XT1799-2 | On, with its own configuration |

Single or dual SIM is also detected from the bootloader, including the number of
SIM slots shown by Android. No model has been tested
on a phone yet. If your XT1795 has NFC, please open an issue: the public
specifications for this model disagree.

## Building

You need a working LineageOS 23.2 build environment with the source already
synced. Run every command from the root of the LineageOS source.

1. Clone this tree:

   ```bash
   git clone -b lineage-23.2 https://github.com/zanfss0/android_device_motorola_montana_lineage23 device/motorola/montana
   ```

2. Install the local manifest and sync again. This downloads the kernel and
   `hardware/motorola`:

   ```bash
   mkdir -p .repo/local_manifests
   cp device/motorola/montana/local_manifests/montana.xml .repo/local_manifests/
   repo sync
   ```

3. Apply the montana patch to the kernel:

   ```bash
   git -C kernel/motorola/msm8953 am "$PWD/device/motorola/montana/patches/kernel/0001-ARM64-montana-bring-up-for-Android-16.patch"
   ```

4. Download the proprietary blobs and generate `vendor/motorola/montana`:

   ```bash
   ./device/motorola/montana/tools/fetch-blobs.sh
   ```

5. Build the ROM:

   ```bash
   source build/envsetup.sh
   breakfast montana
   brunch montana
   ```

SELinux stays **enforcing**, also on the first boot. If something does not work,
collect the denials and add the missing rules to `sepolicy/vendor`:

```bash
adb shell dmesg | grep 'avc: *denied'
```

### Stock blobs

`tools/fetch-blobs.sh` downloads 59 original blobs of the last RETBR firmware from
a public dump and verifies them against `tools/stock-blobs.sha1`. They cover the
audio calibration, camera tuning and sensor drivers, fingerprint service,
touchscreen firmware and the Brazilian Wi-Fi calibration. To use your own
extracted firmware instead:

```bash
STOCK_DUMP=/path/to/dump ./device/motorola/montana/tools/fetch-blobs.sh
```

The other blobs cannot come from the stock ROM. Its radio, GPU, DRM and camera
core blobs were made for Android 8.1 and the 3.18 kernel, so newer versions from
other Motorola and MSM8937/MSM8953 devices are used.

If your phone is not a Brazilian model, use the Wi-Fi calibration of your region:
replace `WCNSS_qcom_wlan_nv_Brazil.bin` with `WCNSS_qcom_wlan_nv.bin` in
`proprietary-files.txt` and `tools/stock-blobs.sha1`, with the checksum
`911832fe95a3aa030149e554d88477f0322a7ee2`.

## Before installing

> [!CAUTION]
> Installing this ROM overwrites `system` and `oem` and requires formatting
> `/data`, which erases all apps, photos and files on the phone.

1. **Back up your data** and the `persist`, `modemst1`, `modemst2`, `fsg` and
   `hw` partitions. Copy the backups to a computer. Losing these partitions can
   permanently cost you your IMEI.

   These backups are unique to your phone and contain its IMEI. **Never share or
   upload them, and never flash another phone's backup.** They are not needed to
   build the ROM and are not part of it. Keep them only to restore the same phone
   if something goes wrong.
2. **Check the firmware.** The phone must be on the stock Android 8.1 (Oreo)
   firmware.
3. **Check the partition sizes.** Boot into a custom recovery, connect the phone
   and run this read-only script from the source root:

   ```bash
   ./device/motorola/montana/tools/check-partitions.sh
   ```

   If any line says `FAIL`, **do not install**. The sizes in `BoardConfig.mk`
   must be corrected first.
4. **Install the recovery from this build first.** Older TWRP and OrangeFox
   recoveries cannot mount dynamic partitions.
   Recovery images built with a kernel patch from before 30 December 2026 do not
   start. Apply the current patch again and rebuild, or replace the kernel inside
   the image with `tools/fix-recovery.py`.
5. **Format `/data`** before the first boot.

To go back to LineageOS 18.1, restore the stock firmware first.

## Known limitations

- **No `/data` encryption.** LineageOS 18.1 used full-disk encryption (FDE),
  which Android 16 no longer supports. File-based encryption (FBE) stays
  off: this kernel only has the old v1 key handling, the `sanders` tree does not use
  it either, and a mistake there can make `/data` unreadable. It has to be tested
  on a phone first.
- **The recovery image may be too large.** The partition is only 16.1 MiB, while
  `sanders` has 20.1 MiB. The kernel and
  `dt.img` leave about 7.7 MiB of it for the ramdisk. If the build
  reports that the image is too big, remove `fastbootd` from `device.mk` or disable
  unneeded options in the kernel's `montana_recovery_defconfig`.
- **The boot image is close to its limit too.** The kernel and `dt.img` leave about
  2.5 MiB of the 16 MiB partition for the ramdisk.
- **Home button gestures:** the option to disable the hardware key is gone,
  because LineageOS 23.2 removed the interface behind it.
- **Old kernel:** Android 16 officially requires a newer kernel than 4.9. The tree
  reports a newer version to the BPF loader and relies on the eBPF backports.
- **RIL:** the tree always uses `qcrild`, like the official MSM8937 trees.

## Credits

- **LineageOS:** Bruno Martins and the other authors of the `montana`,
  `msm8937-common` and `mithorium` trees
- **JarlPenguin:** the original tree this repository is based on
- **mthlma:** `montana` vendor blobs
- **wiktorek140:** port of the 4.9 kernel to `montana`
- **Sanders-Revived:** eBPF kernel and the `sanders` tree

## License

Original contributions made for this `lineage-23.2` port are licensed under the
[GNU General Public License, version 3](LICENSE). You may use, study, modify and
share them. If you distribute a modified version, you must provide its source
code under the same license.

The GPLv3 does **not** replace the licenses of third-party files:

- Files with their own license or copyright notice stay under those terms. Most
  are Apache 2.0 or BSD, from LineageOS, AOSP, The Linux Foundation and others.
- `idc/uinput-fpc.idc` and `keylayout/uinput-fpc.kl` are licensed under GPLv2.
- The kernel patch in `patches/kernel` follows the Linux kernel license (GPLv2).
- Some files in `configs/camera`, `configs/sensors` and `gps/etc` carry Qualcomm
  proprietary notices. They are not covered by the GPLv3.
- Files imported from other projects without a notice stay under the license of
  the project they came from.
- The proprietary blobs downloaded by `tools/fetch-blobs.sh` are not part of this
  repository and are not covered by its license.
