# Android 17 signing for SM-T545

[V] Use the [WSL build flow](current-state.md#build-flow-windows-pc-wsl2-ubuntu)
for both normal and diagnostic builds. The project uses LineageOS post-build
signing. The two checkouts remain free of private keys. The external boot
image follows the [separate boot procedure](boot-from-source.md).

## Source review and choice

[V] The following files were checked on the LineageOS `lineage-24.0` branches.
The manifest tracks the shared scripts project on `main`.

- [V] [vendor/lineage/config/common.mk](https://github.com/LineageOS/android_vendor_lineage/blob/be774b63454706df377dffaeaa2f55a06a4ecb72/config/common.mk#L300-L308)
  optionally includes `vendor/lineage-priv/keys/keys.mk`.
  [The manifest](https://github.com/LineageOS/android/blob/lineage-24.0/snippets/lineage.xml)
  supplies the [template](https://github.com/LineageOS/scripts/blob/9db5ac18d38df833e00eb70a981b855132c6b6b1/lineage-priv-template/keys.mk).
  It sets `PRODUCT_DEFAULT_DEV_CERTIFICATE` and per-module overrides.
  [core/config.mk](https://github.com/LineageOS/android_build/blob/lineage-24.0/core/config.mk#L858-L864)
  selects the development certificate. [Soong's APEX key lookup](https://github.com/LineageOS/android_build_soong/blob/lineage-24.0/apex/key.go#L78-L112)
  can fall back to module-local keys. The wrapper rejects a second signing
  configuration at that include path.
- [D] [LineageOS Signing Builds](https://wiki.lineageos.org/signing_builds/)
  documents the template and the manual target-files workflow, including
  extra APKs in mainline modules and the two signatures required for each APEX.
  [V] The private inventory combines the guide's 75 APEX names with the
  template's certificate names. The union reserved 81 module names,
  including names that may never ship on this tablet; the vendor audio APEX
  found on the first PC run makes 82.
- [V] [core/Makefile](https://github.com/LineageOS/android_build/blob/lineage-24.0/core/Makefile#L5875-L6005)
  builds host tools independently of OTA eligibility. It also
  [writes signing metadata](https://github.com/LineageOS/android_build/blob/lineage-24.0/core/Makefile#L6967-L6978).
  We run `m target-files-package otatools` with the existing job limit.
  The initial product directory contains development intermediates.
- [V] [sign_target_files_apks.py](https://github.com/LineageOS/android_build/blob/lineage-24.0/tools/releasetools/sign_target_files_apks.py#L1494-L1512)
  maps testkey/devkey to releasekey and handles platform, shared, media,
  networkstack, sdk_sandbox and bluetooth. Our script adds NFC explicitly,
  maps certificate paths in `META/apkcerts.txt`, and maps external APKs
  and the guide's extra APKs to releasekey. Unknown signing roles stop the
  build. The signer also updates the OTA trust certificates, SELinux
  certificate references and build tags. No OTA zip is produced.
- [V] For each non-presigned entry in `META/apexkeys.txt`, the script passes
  both `--extra_apks` for the container and `--extra_apex_payload_key` for
  the payload. [apex_utils.py](https://github.com/LineageOS/android_build/blob/lineage-24.0/tools/releasetools/apex_utils.py#L349-L405)
  handles embedded APKs, signs the payload, updates its public key and
  signs the container. [The payload verifier](https://github.com/LineageOS/android_build/blob/lineage-24.0/tools/releasetools/apex_utils.py#L220-L260)
  uses avbtool. If the tool name is missing in the metadata, the wrapper
  adds it to a temporary copy. [BoardConfig.mk](../device/samsung/gtactivexl/BoardConfig.mk#L21-L26)
  disables partition AVB and the Android kernel and recovery builds.
  No partition AVB key, vbmeta change or boot signing is involved.
- [V] The [MindTheGapps arm64](https://github.com/MindTheGapps/vendor_gapps/blob/cinnamonbun/arm64/Android.bp)
  and [common](https://github.com/MindTheGapps/vendor_gapps/blob/cinnamonbun/common/Android.bp)
  prebuilts and [local Pixel imports](../device/samsung/gtactivexl/prebuilt-pixel/Android.bp)
  declare presigned APKs. We exclude `PRESIGNED` entries from overrides and
  compare their packaged bytes. For other top-level APKs, APEXes and CAPEXes
  we check the signing certificate with apksigner and check embedded APEX
  public keys against the corresponding private payload keys.
- [V] [The signer rebuilds images](https://github.com/LineageOS/android_build/blob/lineage-24.0/tools/releasetools/sign_target_files_apks.py#L2059-L2084).
  [img_from_target_files.py](https://github.com/LineageOS/android_build/blob/lineage-24.0/tools/releasetools/img_from_target_files.py#L120-L166)
  collects images into another zip. For this fixed layout we extract
  `IMAGES/system.img` and `IMAGES/vendor.img` directly from signed target-files.
  The AP packer checks the completed set, preserves sparse images and converts
  raw images with img2simg. The tar is an Odin transport, not a signed OTA.

## Key handling and offline checks

[V] The generator uses OpenSSL with the unencrypted RSA format of
[development/tools/make_key](https://github.com/LineageOS/android_development/blob/lineage-24.0/tools/make_key).
It generates 12 RSA-2048 role pairs and a separate RSA-4096 container pair
and RSA-4096 payload key per reserved module. The SHA-256 manifest detects
accidental changes. It is not a substitute for an independent encrypted backup.

[V] In `t545-build`, a temporary home produced 267 key and certificate files.
The check covered the manifest, modes, matching public keys for the eight
required roles and an APEX container, a 4096-bit payload, refusal to overwrite,
rejection inside both source trees and detection of a changed key. The actual
LineageOS metadata readers and mapping functions matched all 12 roles,
81 APEX pairs, the testkey alias and synthetic presigned entries.

[V] A second temporary fixture used simulated Android build and target-files
signing commands with real OpenSSL, apksigner, avbtool and img2simg. Normal
and diagnostic APs contained boot, system and vendor. Missing keys stopped
both variants. A changed presigned package blocked packaging. Explicit test
mode logged a warning and its images required the same opt-in for repacking.
The temporary homes and all generated keys were removed.

[V] First PC run (2026-12-14): `apkcerts.txt` also lists CTS test APKs that are
never installed (`ApkRemoveAppLocalesInLocaleConfig.apk`); the signer now maps only
packages present in the target-files zip. The product installs one APEX outside the
reserved list, the vendor `com.android.hardware.audio`, now added to it.
`T545_SIGN_ONLY=1 bash scripts/wsl/build-los24.sh` re-signs the existing target-files
without compiling.

[V] When an installed APEX has no key, add its name to `scripts/wsl/apex-keys-los24.txt`
and run `bash scripts/wsl/make-keys-los24.sh --add-missing`. It verifies the existing
files against `SHA256SUMS`, creates only the missing set, never rewrites an existing key
and updates `SHA256SUMS`. Update the backup afterwards. Never regenerate the whole set.

[V] The first complete runs (2026-12-14) signed, packed and booted: `release-keys` tags, apps and
Google services start, and a second build with the same keys installed over the first without a
wipe. A build tag alone cannot prove signing: the signer's package counts (175 re-signed,
31 presigned unchanged) and the presigned byte comparison are the evidence.
