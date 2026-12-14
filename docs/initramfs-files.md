# Android 17 initramfs inventory

[V] The old script created only `/ovl/init.rc` on a fresh tmpfs when
`t545.a17=1`. Only its other branch copied the init directory to
`/ovl/init`. The test for `/ovl/init/hw/init.rc` therefore skipped the
entire legacy overlay, including the host key copy. The current script
requires both Android and A17 flags and hands off to the staged static
init. It has no Android 16 fallback. The kernel still uses
`firmware_class.path=/km/regdb` from the board boot arguments.

[V] The two newc manifests account for all 144 original entries, including
directories. The normal image keeps 14 paths and drops 130. Kept paths
can have new sources, permissions or contents. The cpio end marker is
archive metadata. The table describes ramdisk membership only.

| Path | Decision | Reason |
| --- | --- | --- |
| `/` | [V] Keep | Root of the archive |
| `/bin` | [V] Keep | Executables and BusyBox applet symlinks |
| `/bin/busybox` | [V] Keep | Pinned Ubuntu Noble static shell and utilities |
| `/bin/init_first_stage` | [V] Keep | Static first-stage executable supplied by the WSL build |
| `/bin/reboot2` | [V] Keep | Built from boot/kexec/reboot2.c for the existing timer hook |
| `/dev` | [V] Keep | devtmpfs mount point |
| `/init` | [V] Keep | A17-only shell entry point from boot/a17/init |
| `/km` | [V] Keep | Parent of the kernel firmware search directory |
| `/km/.t545-postboot.sh.pre-lkm904` | [V] Remove | Historical backup, no A17 consumer |
| `/km/.t545-postboot.sh.pre-respectorient` | [V] Remove | Historical backup, no A17 consumer |
| `/km/T545FrameworkOverlay.apk` | [V] Remove | Legacy package overlay, unused by A17 init |
| `/km/T545FrameworkOverlay.apk.before_lkm908` | [V] Remove | Historical backup, no A17 consumer |
| `/km/T545FrameworkOverlay.apk.before_lkm924` | [V] Remove | Historical backup, no A17 consumer |
| `/km/T545FrameworkOverlay.apk.lkm924` | [V] Remove | Historical backup, no A17 consumer |
| `/km/T545LineageSdkOverlay.apk` | [V] Remove | Legacy package overlay, unused by A17 init |
| `/km/T545WifiOverlay.apk` | [V] Remove | Legacy package overlay, unused by A17 init |
| `/km/adb_keys` | [V] Remove | No embedded host authorization in the A17 ramdisk |
| `/km/android.hardware.bluetooth-V1-ndk.so` | [V] Remove | Library for the removed overlay |
| `/km/ath10k` | [V] Remove | Legacy Wi-Fi overlay, outside the regdb search directory |
| `/km/ath10k/firmware-5.bin` | [V] Remove | Legacy Wi-Fi overlay, outside the regdb search directory |
| `/km/audio_policy_configuration.xml` | [V] Remove | Audio policy used only by the removed overlay |
| `/km/audio_policy_configuration.xml.before_lkm910` | [V] Remove | Historical backup, no A17 consumer |
| `/km/libhexagonrpc.so` | [V] Remove | Library for the removed overlay |
| `/km/manifest.xml` | [V] Remove | Legacy manifest overlay, A17 uses the built system and vendor manifests |
| `/km/regdb` | [V] Keep | Directory selected by firmware_class.path |
| `/km/regdb/regulatory.db` | [V] Keep | Wireless regulatory database |
| `/km/regdb/regulatory.db.p7s` | [V] Keep | Matching upstream signature |
| `/km/sepolicy` | [V] Remove | Legacy policy overlay, A17 uses compiled policy |
| `/km/sepolicy/t545_base.cil` | [V] Remove | Legacy policy overlay, A17 uses compiled policy |
| `/km/sepolicy/t545_file_contexts` | [V] Remove | Legacy policy overlay, A17 uses compiled policy |
| `/km/sepolicy/t545_file_contexts.before_lkm913` | [V] Remove | Historical backup, no A17 consumer |
| `/km/sepolicy/t545_manual.cil` | [V] Remove | Legacy policy overlay, A17 uses compiled policy |
| `/km/sepolicy/t545_manual.cil.before_lkm913` | [V] Remove | Historical backup, no A17 consumer |
| `/km/sepolicy/t545_rules.cil` | [V] Remove | Legacy policy overlay, A17 uses compiled policy |
| `/km/sepolicy/t545_rules2.cil` | [V] Remove | Legacy policy overlay, A17 uses compiled policy |
| `/km/sepolicy/t545_rules3.cil` | [V] Remove | Legacy policy overlay, A17 uses compiled policy |
| `/km/sepolicy/t545_rules4.cil` | [V] Remove | Legacy policy overlay, A17 uses compiled policy |
| `/km/sepolicy/t545_rules4.cil.before_lkm931` | [V] Remove | Historical backup, no A17 consumer |
| `/km/sepolicy/t545_rules4.cil.before_lkm932` | [V] Remove | Historical backup, no A17 consumer |
| `/km/sepolicy/t545_rules4.cil.before_lkm935` | [V] Remove | Historical backup, no A17 consumer |
| `/km/sepolicy/t545_rules4.cil.before_lkm936` | [V] Remove | Historical backup, no A17 consumer |
| `/km/stockvintf` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/android.hardware.atrace@1.0-service.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/android.hardware.cas@1.2-service.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/android.hardware.dumpstate@1.1-service-lazy.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/android.hardware.gnss@2.1-service-qti.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/android.hardware.health@2.1-samsung.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/android.hardware.sensors@2.0-multihal.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/android.hardware.usb@1.1-service.wahoo.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/android.hardware.wifi.hostapd.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/android.hardware.wifi@1.0-service.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/engmode_manifest.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/hyper-default-sec.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/lights-default-sec.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/manifest.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/manifest_android.hardware.drm@1.3-service.clearkey.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/manifest_android.hardware.drm@1.3-service.widevine.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/power-samsung.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/sec_c2_manifest_default.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/vaultkeeper_manifest.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/vendor.qti.hardware.servicetracker@1.2-service.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/vendor.samsung.hardware.authfw@1.0-manifest.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/vendor.samsung.hardware.hqm@1.0-manifest.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/vendor.samsung.hardware.thermal@1.0-manifest.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/vendor.samsung.hardware.tlc.atn@1.0-manifest.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/vendor.samsung.hardware.tlc.iccc@1.0-manifest.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/vendor.samsung.hardware.tlc.snap@1.0-manifest.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/vendor.samsung.hardware.tlc.tima@1.0-manifest.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/vendor.samsung.hardware.wifi.hostapd.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/stockvintf/manifest/vendor.samsung.hardware.wifi@2.0-service.xml` | [V] Remove | Stock manifest reference, unused by A17 init |
| `/km/t545-auditrate` | [V] Remove | Program used only by the removed overlay |
| `/km/t545-bluetooth-hal` | [V] Remove | Program used only by the removed overlay |
| `/km/t545-cachelog.sh` | [V] Remove | Helper for the removed overlay |
| `/km/t545-cachelog.sh.before_lkm905` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-cachelog.sh.before_lkm933` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-charger.sh` | [V] Remove | Helper for the removed overlay |
| `/km/t545-fstab.zram` | [V] Remove | Legacy zram configuration for the removed overlay |
| `/km/t545-gfx.sh` | [V] Remove | Helper for the removed overlay |
| `/km/t545-gfx.sh.before_lkm906` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-gfx.sh.before_lkm913` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-hexagonrpcd` | [V] Remove | Program used only by the removed overlay |
| `/km/t545-jack.sh` | [V] Remove | Helper for the removed overlay |
| `/km/t545-keymint-service` | [V] Remove | Program used only by the removed overlay |
| `/km/t545-light-service` | [V] Remove | Program used only by the removed overlay |
| `/km/t545-modem.sh` | [V] Remove | Helper for the removed overlay |
| `/km/t545-modem.sh.before_lkm913` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-postboot.sh` | [V] Remove | Helper for the removed overlay |
| `/km/t545-postboot.sh.before_lkm905` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-postboot.sh.before_lkm924` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-postboot.sh.before_lkm925` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-postboot.sh.before_lkm933` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-postboot.sh.before_lkm934` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-postboot.sh.before_lkm937` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-prep.sh` | [V] Remove | Helper for the removed overlay |
| `/km/t545-prep.sh.before_frp` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-prep.sh.before_lkm906` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-prep.sh.before_lkm907` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-prep.sh.before_lkm912` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-prep.sh.before_lkm926` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-prep.sh.before_lkm929` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-prep.sh.before_lkm930` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-rmtfs` | [V] Remove | Program used only by the removed overlay |
| `/km/t545-rw-head.sh` | [V] Remove | Helper for the removed overlay |
| `/km/t545-rw-head.sh.before_lkm919` | [V] Remove | Historical backup, no A17 consumer |
| `/km/t545-seccomp.sh` | [V] Remove | Helper for the removed overlay |
| `/km/t545-tqftpserv` | [V] Remove | Program used only by the removed overlay |
| `/km/t545-usb.sh` | [V] Remove | Helper for the removed overlay |
| `/km/t545-usblog.sh` | [V] Remove | Helper for the removed overlay |
| `/km/t545-venus.sh` | [V] Remove | Helper for the removed overlay |
| `/km/t545-vibrator-service` | [V] Remove | Program used only by the removed overlay |
| `/km/vintf` | [V] Remove | Legacy manifest overlay, A17 uses the built system and vendor manifests |
| `/km/vintf/android.hardware.bluetooth-service.xml` | [V] Remove | Legacy manifest overlay, A17 uses the built system and vendor manifests |
| `/km/vintf/android.hardware.graphics.allocator@4.0.xml` | [V] Remove | Legacy manifest overlay, A17 uses the built system and vendor manifests |
| `/km/vintf/android.hardware.graphics.mapper@4.0.xml` | [V] Remove | Legacy manifest overlay, A17 uses the built system and vendor manifests |
| `/km/vintf/android.hardware.media.c2-v4l2.xml` | [V] Remove | Legacy manifest overlay, A17 uses the built system and vendor manifests |
| `/km/vintf/android.hardware.security.keymint-service.xml` | [V] Remove | Legacy manifest overlay, A17 uses the built system and vendor manifests |
| `/km/vintf/android.hardware.security.secureclock-service.xml` | [V] Remove | Legacy manifest overlay, A17 uses the built system and vendor manifests |
| `/km/vintf/android.hardware.security.sharedsecret-service.xml` | [V] Remove | Legacy manifest overlay, A17 uses the built system and vendor manifests |
| `/km/vintf/android.hardware.vibrator.xml` | [V] Remove | Legacy manifest overlay, A17 uses the built system and vendor manifests |
| `/km/vintf/hwc3-drm.xml` | [V] Remove | Legacy manifest overlay, A17 uses the built system and vendor manifests |
| `/km/zz_t545_gfx.rc` | [V] Remove | Service definitions for the removed overlay |
| `/km/zz_t545_gfx.rc.before_lkm906` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_gfx.rc.before_lkm913` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_gfx.rc.before_lkm937` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_km.rc` | [V] Remove | Service definitions for the removed overlay |
| `/km/zz_t545_km.rc.before_frp` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_km.rc.before_lkm906` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_km.rc.before_lkm907` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_km.rc.before_lkm908` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_km.rc.before_lkm909` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_km.rc.before_lkm913` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_km.rc.before_lkm918` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_km.rc.before_lkm926` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_stubs.rc` | [V] Remove | Service definitions for the removed overlay |
| `/km/zz_t545_stubs.rc.before_lkm906` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_stubs.rc.before_lkm907` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_stubs.rc.before_lkm909` | [V] Remove | Historical backup, no A17 consumer |
| `/km/zz_t545_v4l2c2.rc` | [V] Remove | Service definitions for the removed overlay |
| `/km/zz_zram.rc` | [V] Remove | Service definitions for the removed overlay |
| `/proc` | [V] Keep | procfs mount point |
| `/sys` | [V] Keep | sysfs mount point |
| `/tmp` | [V] Keep | Temporary directory, mode 1777 |
