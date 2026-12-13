# Source import verification

[V] Phase 1 uses the revision recorded in each area's NOTICE and compares
against the preparation scripts and local changes at `dbe1195`. The
three original license texts are in `LICENSES/`. The scripts still use
their old inputs during this phase. In particular, the GMS patch moved
out of the device overlay. Wait for phase 2 before preparing a new PC
build from this checkout.

## Device tree

[V] On the Mac, the reference was produced with the device-only block
of the old preparation script in a temporary directory. It used the
pinned tree, removed rootdir/etc/adb_keys and overlaid the old custom
files with rsync excluding /patches. Only sed's in-place and append
syntax was adapted for BSD sed. A separate GNU sed check in t545-build
also matched. The comparison used an independently merged tree.

[V] Both recursive diffs were empty. The exported Git tree has 172 files.
The working copy comparison included the existing ignored bootanimation.zip
on both sides, for 173 files. The archive stays out of Git. The three
original device-local patch files remain for exact tree equality.
The product inherits t545-custom.mk and MindTheGapps. BoardConfig includes
sepolicy-custom, fstab has no nobarrier, and both speakers have the
63/2/6 noise gate settings. No adb_keys file is present. The existing
conditional PRODUCT_ADB_KEYS setting for debug builds is unchanged.

## Android patches

[V] The [SHA-256 manifest](checksums/android-patches.sha256) was computed
from the 37 original patch-directory files plus the local GMS identity
patch before its move. Recursive comparison and all 38 checksums matched
the staged Git export. These include the 19 patches selected by the old
script, 12 historical codec diffs, two libcamera diffs, three codec service
files, README and libcamera base information. The historical codec series
is separate from the cumulative patch. The comparison covers file contents
and membership. No LineageOS build or application to a synced PC tree was
performed.

[V] To check file contents from the repository root on the Mac, run

```bash
(cd android/patches && shasum -a 256 -c ../../docs/checksums/android-patches.sha256)
```

## Build recipes

[V] All 17 original recipe and cross files matched the pinned source.
The 15 shell files passed `bash -n`. They are archived references with
machine-specific paths and cleanup commands. None was executed.
The Mesa 26.2.5 recipe selects Freedreno and Turnip for both ARM targets.
The libcamera base and diffs are under `android/patches/libcamera/`.
No dedicated rmtfs, tqftpserv or hexagonrpcd recipe was present in the
pinned build-recipes directory. Vendor classification and rebuilding
belong to phase 4.
