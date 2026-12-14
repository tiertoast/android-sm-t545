# A17 vendor sources for SM-T545

[V] The inventory covers **100/100** regular files in the former populated tree, including
the contents of all five directory rules in `device.mk`. There are 44 stock copies, 9 modified
stock files, 18 port-built ELFs and 29 other inputs. The last group includes the kernel modules,
the NDK runtime, the IPA signature, five camera configurations and four upstream binaries.
[I] Attribution of compiled files to the port build is inferred from the recipes, interfaces
and embedded strings. It does not establish who built an individual file.

## Reproduce in t545-build

[V] Run from the repository root on the Mac. Use a fresh private workspace on the VM's ext4
filesystem. The inputs are the single stock `firmware/SM-T545_*.zip` (T545XXS4CWJ1),
the 18 self-built modules in `kernel/out/a17`, this checkout and upstream downloads.
Keep the extracted trees, signing key and archive private and out of Git.

```bash
orb -m t545-build bash -e <<'VM'
mkdir -p "$HOME/t545/a17"
work=$(mktemp -d "$HOME/t545/a17/vendor.XXXXXXXX")
echo "$work"
bash scripts/orb/extract-stock-vendor.sh "$work/stock"
bash scripts/orb/build-vendor-a17.sh "$work/build"
python3 scripts/a17_populate_vendor.py device/samsung/gtactivexl/device.mk \
    "$work/stock" kernel/out/a17 "$work/build/built" "$work/tree"
python3 scripts/orb/verify-vendor-a17.py "$work/tree"
mkdir -p firmware/per-pc
archive="firmware/per-pc/vendor-gtactivexl-$(basename "$work").tar.gz"
tar -czf "$archive" -C "$work/tree" .
sha256sum "$archive"
VM
```

[V] The archive root contains the vendor files directly. Transfer it privately to WSL2
and pass its path to `scripts/wsl/prepare-los24.sh`. No ROM build or tablet test is included.
The extractor streams the AP member through lz4, converts the sparse image with simg2img,
checks the ext4 SHA-256 and uses debugfs without mounting it. File ownership from the image
is unnecessary for staging. The output tree must be new.

[V] The tested Ubuntu arm64 environment has Python 3, Git, curl, lz4, simg2img, e2fsprogs,
Clang/LLVM 18, LLD, binutils, build-essential, flex, bison, patch, Perl and OpenSSL.
The wrapper downloads additional Ubuntu tools into the workspace and installs Python tools
in a private environment. Native Clang uses the r27c NDK sysroot and compiler runtime at API 34.
`build-recipes/vendor/fetch.sh` pins the inputs. Mesa's Meson wraps fetch further dependencies.
The build used cached verified archives and fresh build directories. The libyuv archive changed
checksum across downloads, so the recipe checks out the same Git commit directly. The resulting
source trees compared equal.

## Transformations and independent inputs

[V] `scripts/a17_vendor.tsv` records output, recipe, input and expected SHA-256. A dash denotes
a local build output or kernel module. The population script checks the remaining 62 hashes
before publishing. It reads no release partition. The following edits reproduce the reference bytes.

- [V] Goodix uses stock `fingerprint.default.so` with bytes at offset 2300 changed from
  `00 03` to `01 02`. Gatekeeper changes its dependency from `libcrypto.so` to `libcrv300.so`.
  The matching library comes from AOSP VNDK v30 arm64 with the same SONAME substitution.
  QSEE changes the device string from `/dev/ion` to `/dev/qio`.
- [V] The AK991x orientation changes from −Y/+X to +Y/−X. ICM4x6xx changes from −Y/−X
  to +Y/+X with LF line endings. Both NFC files drop lines starting with `+TGY` and add
  explanatory headers. The NXP file also appends `etc/nfc/libnfc-nxp_RF.conf` under a divider.
- [V] Lens shading reads four 17×13 little-endian float planes from stock sensor tuning.
  For S5K3L6 use byte offset 308508, grid origin (36/136, 36/136) and steps
  (2104/2176, 1560/1632). For S5K4HA use 287196, (8/52, 6/52) and (51/52, 51/52).
  Bilinear interpolation and rounding to Q10 reproduce all 1,768 values.
  [I] These parameters were fitted to the reference grids and apply to this firmware revision.
- [V] The camera YAML files use the local CC0 runtime configs and patched libcamera simple IPA data.
  `color.patch` adds the S5K3L6 6500 K color matrix. The Bluetooth and Wi-Fi files use
  linux-firmware at the revision pinned in the fetch script.

## Offline comparison

[V] The audit compared the new tree with the previous population script's output using the
same kernel modules. To repeat with an existing reference tree, supply that directory as the
second argument to `scripts/orb/verify-vendor-a17.py`. The archive passed extraction and comparison.
**80 files were byte-identical**. The other 20 are the 18 port-built ELFs, the repackaged NDK
runtime and the new signature. All 19 ELFs passed architecture and LOAD alignment checks.
SONAMEs, NEEDED lists, defined dynamic symbol names, selected feature strings and service paths
matched. These checks do not establish runtime compatibility.

- [V] Both Mesa ABIs report `26.2.5-lto` in Gallium and Turnip, with freedreno, Android EGL
  and GLES 1/2 entry points. The builds use ThinLTO, the MSM backend and static zstd 1.5.7.
- [V] libcamera v0.7.2 plus the cumulative A17 patch reports `v0.7.2+dirty` versus
  `v0.7.2+45-957d549e-dirty`. The Git suffix and timestamp differ. The T545 ISP, HWGAMMA,
  LSC and LSC_DIR controls, simple IPA, HAL config path and libjpeg-turbo 3.2.0 match.
  The JPEG build date differs. The renamed NDK runtime has the same GNU build ID.
  The build hides static archive symbols, strips before editing ELF metadata and signs the
  final IPA with the build's own key. OpenSSL verified the signature.
- [V] Static rmtfs and tqftpserv use QRTR 1.2. The pinned sources include tqftpserv 1.1.1
  and hexagonrpc 0.5.0. No reliable service version strings were found in the reference.
  The checks cover remoteproc, shared memory, firmware, FastRPC and HEXAGONRPC_FD.
  The rebuilt daemon omits the reference `$ORIGIN/../libhexagonrpc` RUNPATH and retains
  its dependency on `libhexagonrpc.so`. Compiler metadata and stripping differ.
  [I] Exact service source revision equivalence is unconfirmed.

## File inventory [V]

Paths are relative to `vendor/samsung/gtactivexl`. Stock inputs are relative to the extracted
vendor root. See the transformations above for additional inputs.

| Output | Reference class | Reproduction input |
|---|---|---|
| `bin/t545-rmtfs` | Port-built | `linux-msm/rmtfs + qrtr` |
| `bin/t545-tqftpserv` | Port-built | `linux-msm/tqftpserv + qrtr` |
| `bootcount/t545-bootcount.ko` | Other | `kernel/out/a17/t545-bootcount.ko` |
| `camera/etc/libcamera/camera_hal.yaml` | Other | `build-recipes/vendor/camera/camera_hal.yaml` |
| `camera/etc/libcamera/configuration.yaml` | Other | `build-recipes/vendor/camera/configuration.yaml` |
| `camera/etc/libcamera/ipa/simple/s5k3l6.yaml` | Other | `libcamera/src/ipa/simple/data/s5k3l6.yaml + color.patch` |
| `camera/etc/libcamera/ipa/simple/s5k4ha.yaml` | Other | `libcamera/src/ipa/simple/data/s5k4ha.yaml` |
| `camera/etc/libcamera/ipa/simple/uncalibrated.yaml` | Other | `libcamera/src/ipa/simple/data/uncalibrated.yaml` |
| `camera/etc/libcamera/lsc_2104x1560.txt` | Modified stock | `lib/camera/s5k3l6tuned.bin` |
| `camera/etc/libcamera/lsc_3264x2448.txt` | Modified stock | `lib/camera/s5k4hatuned.bin` |
| `camera/lib64/hw/camera.libcamera.so` | Port-built | `libcamera v0.7.2 + A17 patch` |
| `camera/lib64/libcamera/ipa/ipa_soft_simple.so` | Port-built | `libcamera v0.7.2 + A17 patch` |
| `camera/lib64/libcamera/ipa/ipa_soft_simple.so.sign` | Other | `Local IPA signature` |
| `camera/lib64/libcamera-base.so` | Port-built | `libcamera v0.7.2 + A17 patch` |
| `camera/lib64/libcamera.so` | Port-built | `libcamera v0.7.2 + A17 patch` |
| `camera/lib64/libcxx_libcamera.so` | Other | `NDK r27c libc++_shared.so` |
| `camera/modules/t545-icp.ko` | Other | `kernel/out/a17/t545-icp.ko` |
| `firmware/CAMERA_ICP.elf` | Stock | `firmware/CAMERA_ICP.elf` |
| `firmware/a630_gmu.bin` | Stock | `firmware/a630_gmu.bin` |
| `firmware/a630_sqe.fw` | Stock | `firmware/a630_sqe.fw` |
| `firmware/crbtfw21_lfw.tlv` | Other | `linux-firmware/qca/crbtfw21.tlv` |
| `firmware/crnv21_lfw.bin` | Other | `linux-firmware/qca/crnv21.bin` |
| `firmware/firmware-5.bin` | Other | `linux-firmware/ath10k/WCN3990/hw1.0/firmware-5.bin` |
| `fp/lib64/hw/fingerprint.goodix.so` | Modified stock | `lib64/hw/fingerprint.default.so` |
| `fp/lib64/hw/gatekeeper.mdfpp.so` | Modified stock | `lib64/hw/gatekeeper.mdfpp.so` |
| `fp/lib64/libQSEEComAPI.so` | Modified stock | `lib64/libQSEEComAPI.so` |
| `fp/lib64/libbauthserver.so` | Stock | `lib64/libbauthserver.so` |
| `fp/lib64/libbauthtzcommon.so` | Stock | `lib64/libbauthtzcommon.so` |
| `fp/lib64/libcrv300.so` | Other | `AOSP VNDK v30 libcrypto.so` |
| `fp/lib64/libegis_fp_normal_sensor_test.so` | Stock | `lib64/libegis_fp_normal_sensor_test.so` |
| `fp/lib64/libgf_in_system_lib.so` | Stock | `lib64/libgf_in_system_lib.so` |
| `fp/lib64/libqfp_sensortest.so` | Stock | `lib64/libqfp_sensortest.so` |
| `fp/lib64/libsynaFpSensorTestNwd.so` | Stock | `lib64/libsynaFpSensorTestNwd.so` |
| `fp/modules/t545-goodix-fp.ko` | Other | `kernel/out/a17/t545-goodix-fp.ko` |
| `fp/modules/t545-qseecom.ko` | Other | `kernel/out/a17/t545-qseecom.ko` |
| `lte/modules/ipa.ko` | Other | `kernel/out/a17/ipa.ko` |
| `lte/modules/q6cvp.ko` | Other | `kernel/out/a17/q6cvp.ko` |
| `lte/modules/q6cvs.ko` | Other | `kernel/out/a17/q6cvs.ko` |
| `lte/modules/q6mvm.ko` | Other | `kernel/out/a17/q6mvm.ko` |
| `lte/modules/q6voice-common.ko` | Other | `kernel/out/a17/q6voice-common.ko` |
| `lte/modules/q6voice-dai.ko` | Other | `kernel/out/a17/q6voice-dai.ko` |
| `lte/modules/q6voice.ko` | Other | `kernel/out/a17/q6voice.ko` |
| `lte/modules/rmnet.ko` | Other | `kernel/out/a17/rmnet.ko` |
| `mesa/egl/libEGL_mesa.so` | Port-built | `Mesa 26.2.5 arm64` |
| `mesa/egl/libGLESv1_CM_mesa.so` | Port-built | `Mesa 26.2.5 arm64` |
| `mesa/egl/libGLESv2_mesa.so` | Port-built | `Mesa 26.2.5 arm64` |
| `mesa/hw/vulkan.adreno.so` | Port-built | `Mesa 26.2.5 arm64` |
| `mesa/lib32/egl/libEGL_mesa.so` | Port-built | `Mesa 26.2.5 armv7` |
| `mesa/lib32/egl/libGLESv1_CM_mesa.so` | Port-built | `Mesa 26.2.5 armv7` |
| `mesa/lib32/egl/libGLESv2_mesa.so` | Port-built | `Mesa 26.2.5 armv7` |
| `mesa/lib32/hw/vulkan.freedreno.so` | Port-built | `Mesa 26.2.5 armv7` |
| `mesa/lib32/libgallium_dri.so` | Port-built | `Mesa 26.2.5 armv7` |
| `mesa/libgallium_dri.so` | Port-built | `Mesa 26.2.5 arm64` |
| `nfc/libnfc-nci.conf` | Modified stock | `etc/libnfc-nci.conf` |
| `nfc/libnfc-nxp.conf` | Modified stock | `etc/libnfc-nxp.conf` |
| `nfc/modules/pn547-t545.ko` | Other | `kernel/out/a17/pn547-t545.ko` |
| `sensors/bin/t545-hexagonrpcd` | Port-built | `linux-msm/hexagonrpc` |
| `sensors/etc/sensors/config/ak991x_dri_0.json` | Stock | `etc/sensors/config/ak991x_dri_0.json` |
| `sensors/etc/sensors/config/icm4x6xx_0.json` | Stock | `etc/sensors/config/icm4x6xx_0.json` |
| `sensors/etc/sensors/config/lps22hh_0.json` | Stock | `etc/sensors/config/lps22hh_0.json` |
| `sensors/etc/sensors/config/sdm710_ak991x_0.json` | Modified stock | `etc/sensors/config/sdm710_ak991x_0.json` |
| `sensors/etc/sensors/config/sdm710_icm4x6xx_0.json` | Modified stock | `etc/sensors/config/sdm710_icm4x6xx_0.json` |
| `sensors/etc/sensors/config/sdm710_lps22hh_0.json` | Stock | `etc/sensors/config/sdm710_lps22hh_0.json` |
| `sensors/etc/sensors/config/sdm710_power_0.json` | Stock | `etc/sensors/config/sdm710_power_0.json` |
| `sensors/etc/sensors/config/sdm710_vcnl36658_0.json` | Stock | `etc/sensors/config/sdm710_vcnl36658_0.json` |
| `sensors/etc/sensors/config/sns_amd.json` | Stock | `etc/sensors/config/sns_amd.json` |
| `sensors/etc/sensors/config/sns_cm.json` | Stock | `etc/sensors/config/sns_cm.json` |
| `sensors/etc/sensors/config/sns_diag_filter.json` | Stock | `etc/sensors/config/sns_diag_filter.json` |
| `sensors/etc/sensors/config/sns_fmv.json` | Stock | `etc/sensors/config/sns_fmv.json` |
| `sensors/etc/sensors/config/sns_gyro_cal.json` | Stock | `etc/sensors/config/sns_gyro_cal.json` |
| `sensors/etc/sensors/config/sns_mag_cal.json` | Stock | `etc/sensors/config/sns_mag_cal.json` |
| `sensors/etc/sensors/config/sns_rotv.json` | Stock | `etc/sensors/config/sns_rotv.json` |
| `sensors/etc/sensors/config/sns_tilt.json` | Stock | `etc/sensors/config/sns_tilt.json` |
| `sensors/etc/sensors/config/vcnl36658_0.json` | Stock | `etc/sensors/config/vcnl36658_0.json` |
| `sensors/etc/sensors/hals.conf` | Stock | `etc/sensors/hals.conf` |
| `sensors/etc/sensors/sns_reg_config` | Stock | `etc/sensors/sns_reg_config` |
| `sensors/lib64/libdiag.so` | Stock | `lib64/libdiag.so` |
| `sensors/lib64/libhexagonrpc.so` | Port-built | `linux-msm/hexagonrpc` |
| `sensors/lib64/libqmi_cci.so` | Stock | `lib64/libqmi_cci.so` |
| `sensors/lib64/libqmi_common_so.so` | Stock | `lib64/libqmi_common_so.so` |
| `sensors/lib64/libqmi_encdec.so` | Stock | `lib64/libqmi_encdec.so` |
| `sensors/lib64/libsdsprpc.so` | Stock | `lib64/libsdsprpc.so` |
| `sensors/lib64/libsensorslog.so` | Stock | `lib64/libsensorslog.so` |
| `sensors/lib64/libsns_device_mode_stub.so` | Stock | `lib64/libsns_device_mode_stub.so` |
| `sensors/lib64/libsns_fastRPC_util.so` | Stock | `lib64/libsns_fastRPC_util.so` |
| `sensors/lib64/libsns_low_lat_stream_stub.so` | Stock | `lib64/libsns_low_lat_stream_stub.so` |
| `sensors/lib64/libsnsapi.so` | Stock | `lib64/libsnsapi.so` |
| `sensors/lib64/libsnsdiaglog.so` | Stock | `lib64/libsnsdiaglog.so` |
| `sensors/lib64/libssc.so` | Stock | `lib64/libssc.so` |
| `sensors/lib64/libssc_default_listener.so` | Stock | `lib64/libssc_default_listener.so` |
| `sensors/lib64/sensors.grip.so` | Stock | `lib64/sensors.grip.so` |
| `sensors/lib64/sensors.ssc.so` | Stock | `lib64/sensors.ssc.so` |
| `sensors/lib64/vendor.qti.hardware.dsp@1.0.so` | Stock | `lib64/vendor.qti.hardware.dsp@1.0.so` |
| `sensors/rfsa/libsns_device_mode_skel.so` | Stock | `lib/rfsa/adsp/libsns_device_mode_skel.so` |
| `sensors/rfsa/libsns_low_lat_stream_skel.so` | Stock | `lib/rfsa/adsp/libsns_low_lat_stream_skel.so` |
| `venus/modules/v4l2-mem2mem.ko` | Other | `kernel/out/a17/v4l2-mem2mem.ko` |
| `venus/modules/venus-core.ko` | Other | `kernel/out/a17/venus-core.ko` |
| `venus/modules/venus-dec.ko` | Other | `kernel/out/a17/venus-dec.ko` |
| `venus/modules/venus-enc.ko` | Other | `kernel/out/a17/venus-enc.ko` |
| `venus/modules/videobuf2-dma-contig.ko` | Other | `kernel/out/a17/videobuf2-dma-contig.ko` |
