# SPDX-License-Identifier: Apache-2.0
# Stile Pixel preso da PixelOS (suoni e launcher) (gitlab.com/PixelOS-AOSP, ramo seventeen), senza GMS.
# I repository vengono scaricati da prepare-los24.sh in vendor/pixel/{sounds,launcher}.
# I loro products/*.mk richiedono WITH_GMS=true: qui scegliamo i pezzi a mano.

# Font: niente gsans di PixelOS. LineageOS 24 ha già Google Sans Flex (overlay font.googlesansflex attivo)
# e installa già il suo fonts_customization.xml: la copia di PixelOS fa fallire la build (target doppio).

# Suoni Pixel: solo suonerie, notifiche e sveglie (nomi diversi da AOSP) + selettore suonerie Google.
# Niente media/audio/ui: stessi nomi dei suoni di sistema AOSP, stesso conflitto del font.
T545_PIXEL_SND := vendor/pixel/sounds/common/proprietary/product/media/audio
PRODUCT_SOONG_NAMESPACES += vendor/pixel/sounds/common
PRODUCT_COPY_FILES += $(foreach d,alarms notifications ringtones,$(foreach f,$(notdir $(wildcard $(T545_PIXEL_SND)/$(d)/*.ogg)),$(T545_PIXEL_SND)/$(d)/$(f):$(TARGET_COPY_OUT_PRODUCT)/media/audio/$(d)/$(f)))
# Niente ro.config.ringtone/notification_sound/alarm_alert: LineageOS li imposta già e Android 17
# blocca la build sulle proprietà doppie. I suoni Pixel si scelgono da Impostazioni > Suoni.
PRODUCT_PACKAGES += \
    SoundPickerPrebuilt_33000242 \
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
