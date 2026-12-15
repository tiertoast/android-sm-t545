# SPDX-License-Identifier: Apache-2.0
# Device customizations inherited by lineage_gtactivexl.mk

# Hardware keys: WAKE on every key, Lineage filters each one in Settings > Buttons
# (see also overlay/lineage-sdk: config_deviceHardware[Wake]Keys)
PRODUCT_COPY_FILES += \
    device/samsung/gtactivexl/configs/keylayout/gpio-keys.kl:$(TARGET_COPY_OUT_VENDOR)/usr/keylayout/gpio-keys.kl \
    device/samsung/gtactivexl/configs/keylayout/pm8941_resin.kl:$(TARGET_COPY_OUT_VENDOR)/usr/keylayout/pm8941_resin.kl

# S Pen side button settings and key handler (overlay/lineage-sdk: config_deviceKeyHandler*)
PRODUCT_PACKAGES += T545SPen

# Pixel style from PixelOS (sounds, launcher, Wallpaper & style, clocks, At a Glance)
$(call inherit-product, device/samsung/gtactivexl/t545-pixel.mk)

# Kernel review 2026-12-11 (docs/a17-kernel-review.md): RTC clock offset (point 38) and RT threads (point 23).
# prepare-los24.sh adds the sepolicy-custom SELinux directory to BoardConfig.mk (BOARD_VENDOR_SEPOLICY_DIRS).
PRODUCT_COPY_FILES += \
    device/samsung/gtactivexl/rootdir/bin/t545-rtc.sh:$(TARGET_COPY_OUT_VENDOR)/bin/t545-rtc.sh \
    device/samsung/gtactivexl/rootdir/etc/init.t545.custom.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/init.t545.custom.rc \
    device/samsung/gtactivexl/rootdir/etc/init.t545.custom.system_ext.rc:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/init/init.t545.custom.system_ext.rc

# Weather/events in At a Glance (2026-12-13, docs/a17-kernel-review.md): SYSTEM_UI_INTELLIGENCE role for ASI (Android 17
# PCC) and Google app/Play services -> ASI association. Play services' Pixel identity is in the patch
# patches/frameworks_base (like PixelOS PropImitationHooks).
PRODUCT_PACKAGES += T545IntelligenceOverlay
PRODUCT_COPY_FILES += \
    device/samsung/gtactivexl/configs/sysconfig/t545-asi-associations.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/sysconfig/t545-asi-associations.xml
