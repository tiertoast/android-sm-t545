# Task: per-device Bluetooth/Wi-Fi addresses and own signing keys

[V] Historical task brief, completed on 2026-12-14. For current instructions see [Build flow](../current-state.md#build-flow-windows-pc-wsl2-ubuntu).

Brief for an AI agent (Codex, Claude Code). Read `AGENTS.md` first: its operating rules apply in full.
**No flashing, no `adb`, no commands on the tablet, no reads of `efs`.** Commit locally, one commit per topic,
do not push. Stop and report after each part (A, then B). Builds and tests run in the OrbStack VM `t545-build`;
the LineageOS build only runs on the owner's Windows PC (WSL2), so for part B the deliverable is scripts,
documentation and offline checks.

## Goal
1. Neither the repository nor any boot image built from it contains a fixed Bluetooth or Wi-Fi address.
   Each tablet gets its own stable addresses at boot, derived from its serial number. Anyone who clones
   the repository and flashes a build gets addresses of their own tablet, never the owner's or anyone else's.
2. Release builds are signed with keys that the builder generates and keeps outside the repository,
   instead of the public AOSP test-keys. Without keys a release build stops with instructions.

## Starting point [V]
- `boot/a17/sdm670-samsung-gtactivexl.dts` hard-codes another tablet's addresses, with comments naming
  their `efs` source: `bluetooth { local-bd-address = [..] }` (little-endian) and `&wifi { local-mac-address = [..] }`.
  The same values are in the imported `kernel/patches/0001-*.patch` (keep that file verbatim).
- The stage-1 stub already copies the real serial: `patch_serial()` in `boot/stage1/stage1.c` reads
  `androidboot.serialno=` from the bootloader's FDT `/chosen/bootargs` and writes it into a pre-padded slot of
  our DTB (`SERIAL_OFF`/`SERIAL_MAX`, computed by `boot/stage1/groups.py` from `board.dtb`).
  Without a valid token the fallback `1234567` from `boot/a17/bootargs.txt` stays.
- `scripts/orb/build-boot-a17.sh`: mode `own` (takes `init_first_stage`) and the verification modes
  `release|custom|probe`, which must stay byte-identical (`c72ec183…`, `3a303578…`, `894fc838…`).
- `scripts/wsl/build-los24.sh` signs with test-keys ("own release keys come later"). LineageOS branch: `lineage-24.0`
  (`scripts/wsl/setup-los24.sh`).

## Part A: addresses derived at boot

### Design (deviate only with a documented reason)
- In the `own` DTS both properties stay, as 6 zero bytes (placeholders). `groups.py` emits their DTB offsets
  (`BDADDR_OFF`, `WMAC_OFF`; 0 if absent). Fail the build if a property is missing or not 6 bytes long.
- New stub step after `patch_serial()`: when the serial was patched from the bootloader, compute
  - `h_bt = SHA-256("t545-bt-v1" || 0x00 || serial)`, Bluetooth address in display order = `h_bt[0..5]`;
    `local-bd-address` stores it **reversed** (little-endian, as today);
  - `h_wifi = SHA-256("t545-wifi-v1" || 0x00 || serial)`, Wi-Fi address = `h_wifi[0..5]` with
    `byte0 = (byte0 & 0xfc) | 0x02` (unicast, locally administered), stored in display order;
  - reject an all-zero or all-ff result for Bluetooth by taking the next 6 bytes of the hash.
  `serial` is exactly the token copied (no padding). Self-contained SHA-256 in the stub, no libc.
  Trace lines like the existing ones (`stub: bt/wifi address derived`), without printing the addresses or the serial.
- No serial from the bootloader: leave the zeros. **Check in the kernel sources** (`drivers/bluetooth/hci_qca.c`,
  `btqca.c`, `net/bluetooth`, `drivers/net/wireless/ath/ath10k`, `of_get_mac_address`) what a zero address does
  (expected: Bluetooth unconfigured / NVM default, Wi-Fi random) and document it [V] with file and line.
- Optional override for the owner only: if the ignored file `firmware/per-pc/addresses.txt` exists
  (`bt=XX:XX:XX:XX:XX:XX` and `wifi=XX:XX:XX:XX:XX:XX`), mode `own` compiles these values in and the stub skips
  derivation. The build prints a clear warning that this image is personal and must not be shared.
  Validate the format; never echo the values into logs or committed files.
- `scripts/t545-addresses.py <serial>` prints the addresses the stub will derive (host reference implementation).
- Verification modes keep their historical DTS values so that the three reference images stay byte-identical
  (e.g. an override under `boot/verification/`). The historical values may exist only in verification inputs
  and in the imported kernel patch.
- Kernel tree: check whether any DTB built from the patched kernel tree (0001) ends up in a boot image or the vendor.
  If one does, add a local patch in `kernel/patches-t545/` that zeroes both properties there too.
- Remove the `efs` comments with the values from the active DTS; replace them with a pointer to the new doc section.

### Acceptance
- Host test (new, e.g. `scripts/orb/test-stub-identity.sh`): compile the stub's serial and address functions for
  the VM host, feed synthetic bootloader FDTs (valid serial, missing token, too long, invalid characters) and compare
  the resulting DTB bytes with `t545-addresses.py`. Include at least 5 serials.
- `own` build with a stand-in `init_first_stage` (as in phase 3; do not keep or publish the image): both properties
  are zero in `board.dtb`; with a test `addresses.txt` (fake values, deleted afterwards) they hold those values.
- The three verification modes reproduce their SHA-256 exactly.
- `git grep` for the historical addresses (both byte orders, with and without colons, upper and lower case) hits only
  `kernel/patches/0001-*` and the verification inputs.
- Docs: `docs/hardware.md` (addresses: how they are derived, [V]/[I]), `docs/boot-from-source.md` (override,
  `t545-addresses.py`), `docs/current-state.md`. Add a device test plan for the owner: what to check after flashing
  (Wi-Fi address in Settings / `cat /sys/class/net/wlan0/address`, Bluetooth address in Settings, stub trace lines
  in `dmesg`, `getprop ro.serialno` not `1234567`) and that Bluetooth devices must be paired again.

## Part B: own signing keys

### Investigate first, then choose [V]
- How LineageOS `lineage-24.0` supports private keys: `vendor/lineage-priv/keys` (`keys.mk`,
  `PRODUCT_DEFAULT_DEV_CERTIFICATE`), and/or `sign_target_files_apks` + `img_from_target_files`.
  Read the actual sources on GitHub (`LineageOS/android_vendor_lineage`, `android_build`, branch `lineage-24.0`)
  and the LineageOS signing documentation; cite files.
- What must be covered on Android 17: platform/shared/media/networkstack/sdk_sandbox/bluetooth/nfc/releasekey
  certificates, APEX payload and container keys, and AVB if the device config enables it
  (`BOARD_AVB_ENABLE` in `device/samsung/gtactivexl`). Presigned prebuilts (MindTheGapps, Pixel apps) stay as they are.
- Our flow produces images for an Odin AP tar, not OTA zips: the chosen method must produce signed `system`/`vendor`
  images that `build-los24.sh` packs as today.

### Deliverables
- `scripts/wsl/make-keys-los24.sh`: generates the keys once into a directory outside both repositories
  (default `~/t545/keys`, mode 700), with a generic certificate subject (no names, no email; let the owner
  override it). Refuses to overwrite existing keys. Prints a backup reminder.
- `build-los24.sh`: release builds use those keys; without them it stops with the command to create them.
  `T545_TEST_KEYS=1` explicitly allows a test-keys build (warning in the log). Diagnostic builds follow the same rule.
- `.gitignore` guard for key files (`*.pk8`, `*.x509.pem`, `*.pem` outside documented exceptions, `keys/`).
- Docs: `docs/current-state.md` Build flow (one-time key generation, backup, the data wipe needed once when switching
  from test-keys and its procedure, cross-referencing `docs/flash-plan.md`), and replace the "test-keys" notes.
- Checks you can run here: `bash -n`, a dry run of the key script in a temporary HOME (fake `make_key` if needed),
  and no key material in the commits.

## Report
Per part: commits, what was verified and how, what remains for the owner (PC build, device test), open questions.
