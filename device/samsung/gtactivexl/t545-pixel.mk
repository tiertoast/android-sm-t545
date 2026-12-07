# SPDX-License-Identifier: Apache-2.0
# Stile Pixel preso da PixelOS (gitlab.com/PixelOS-AOSP, ramo seventeen), senza GMS.
# I repository vengono scaricati da prepare-los24.sh in vendor/pixel/{gsans,sounds,launcher}.
# I loro products/*.mk richiedono WITH_GMS=true: qui scegliamo i pezzi a mano.

# Font Google Sans (fonts_customization.xml + overlay config_*FontFamily)
$(call inherit-product, vendor/pixel/gsans/common/common-vendor.mk)
PRODUCT_PACKAGE_OVERLAYS += vendor/pixel/gsans/overlay

# Suoni Pixel + selettore suonerie Google
$(call inherit-product, vendor/pixel/sounds/common/common-vendor.mk)
PRODUCT_PRODUCT_PROPERTIES += \
    ro.config.ringtone=Your_new_adventure.ogg \
    ro.config.notification_sound=Eureka.ogg \
    ro.config.alarm_alert=Fresh_start.ogg
PRODUCT_PACKAGES += \
    FrameworkPixelSounds \
    SettingsPixelSounds

# Pixel Launcher versione tablet (sostituisce Trebuchet, anche come schermata Recenti).
# Non includiamo common-vendor.mk del launcher per lasciare fuori l'app Meteo
# (privilegiata, senza elenco privapp-permissions: rischio di blocco all'avvio).
# Permessi privilegiati: elenco completo di Google (configs/permissions), non quello ridotto di PixelOS.
PRODUCT_SOONG_NAMESPACES += vendor/pixel/launcher/common
PRODUCT_PACKAGES += \
    NexusLauncherReleaseTablet \
    FrameworkPixellauncher \
    PixelLauncherOverlay \
    SystemUIPixellauncher
PRODUCT_COPY_FILES += \
    vendor/pixel/launcher/prebuilt/etc/preinstalled-packages-product-pixel_launcher.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/sysconfig/preinstalled-packages-product-pixel_launcher.xml \
    device/samsung/gtactivexl/configs/permissions/privapp-permissions-t545-nexuslauncher.xml:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/permissions/privapp-permissions-t545-nexuslauncher.xml
