# SPDX-License-Identifier: Apache-2.0
# Modifiche nostre al device tree di klarnet2009 (incluso da lineage_gtactivexl.mk tramite prepare-los24.sh)

# Tasti fisici: WAKE su tutti i tasti, Lineage filtra ciascuno con Impostazioni > Pulsanti
# (vedi anche overlay/lineage-sdk: config_deviceHardware[Wake]Keys)
PRODUCT_COPY_FILES += \
    device/samsung/gtactivexl/configs/keylayout/gpio-keys.kl:$(TARGET_COPY_OUT_VENDOR)/usr/keylayout/gpio-keys.kl \
    device/samsung/gtactivexl/configs/keylayout/pm8941_resin.kl:$(TARGET_COPY_OUT_VENDOR)/usr/keylayout/pm8941_resin.kl

# Stile Pixel (font, suoni, launcher) da PixelOS, senza GMS
$(call inherit-product, device/samsung/gtactivexl/t545-pixel.mk)

# Revisione kernel 11/12/2026 (docs/a17-kernel-review.md): offset dell'orologio RTC (punto 38) e thread RT (punto 23).
# La directory SELinux sepolicy-nostro la aggiunge prepare-los24.sh a BoardConfig.mk (BOARD_VENDOR_SEPOLICY_DIRS).
PRODUCT_COPY_FILES += \
    device/samsung/gtactivexl/rootdir/bin/t545-rtc.sh:$(TARGET_COPY_OUT_VENDOR)/bin/t545-rtc.sh \
    device/samsung/gtactivexl/rootdir/etc/init.t545.nostro.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/init.t545.nostro.rc \
    device/samsung/gtactivexl/rootdir/etc/init.t545.nostro.system_ext.rc:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/init/init.t545.nostro.system_ext.rc
