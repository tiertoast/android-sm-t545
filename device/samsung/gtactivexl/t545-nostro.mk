# SPDX-License-Identifier: Apache-2.0
# Modifiche nostre al device tree di klarnet2009 (incluso da lineage_gtactivexl.mk tramite prepare-los24.sh)

# Tasti fisici: WAKE su tutti i tasti, Lineage filtra ciascuno con Impostazioni > Pulsanti
# (vedi anche overlay/lineage-sdk: config_deviceHardware[Wake]Keys)
PRODUCT_COPY_FILES += \
    device/samsung/gtactivexl/configs/keylayout/gpio-keys.kl:$(TARGET_COPY_OUT_VENDOR)/usr/keylayout/gpio-keys.kl \
    device/samsung/gtactivexl/configs/keylayout/pm8941_resin.kl:$(TARGET_COPY_OUT_VENDOR)/usr/keylayout/pm8941_resin.kl

# Stile Pixel (font, suoni, launcher) da PixelOS, senza GMS
$(call inherit-product, device/samsung/gtactivexl/t545-pixel.mk)
