# SPDX-License-Identifier: Apache-2.0
# Stile Pixel preso da PixelOS (suoni, launcher, Sfondo e stile, orologi, At a Glance) (gitlab.com/PixelOS-AOSP, ramo seventeen), senza GMS.
# I repository vengono scaricati da prepare-los24.sh in vendor/pixel/{sounds,launcher,themepicker,clocks}.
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
# Permessi privilegiati: elenco completo di Google (configs/permissions), non quello ridotto di PixelOS.
# PixelLauncherOverlay di PixelOS non c'è: imposta il selettore sfondi di Lineage e andrebbe in conflitto
# con PixelLauncherOverlayThemePicker (stessa priorità).
PRODUCT_SOONG_NAMESPACES += vendor/pixel/launcher/common
PRODUCT_PACKAGES += \
    NexusLauncherReleaseTablet \
    FrameworkPixellauncher \
    SystemUIPixellauncher
PRODUCT_COPY_FILES += \
    vendor/pixel/launcher/prebuilt/etc/preinstalled-packages-product-pixel_launcher.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/sysconfig/preinstalled-packages-product-pixel_launcher.xml \
    device/samsung/gtactivexl/configs/permissions/privapp-permissions-t545-nexuslauncher.xml:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/permissions/privapp-permissions-t545-nexuslauncher.xml

# "At a Glance" (data, meteo, eventi in alto): Android System Intelligence + app Meteo Pixel.
# ASI: APK da gms-17 (Git LFS) in device/samsung/gtactivexl/prebuilt-pixel, scaricato da pixel-los24.sh.
# Meteo: dal repo launcher (namespace già incluso sopra).
PRODUCT_PACKAGES += \
    DevicePersonalizationAiAiPrebuiltPixel2025 \
    WeatherPixelPrebuilt_10006113
PRODUCT_COPY_FILES += \
    vendor/pixel/launcher/common/proprietary/product/etc/default-permissions/default-permissions_pixelweather.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/default-permissions/default-permissions_pixelweather.xml \
    device/samsung/gtactivexl/configs/permissions/privapp-permissions-t545-pixel-product.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/permissions/privapp-permissions-t545-pixel-product.xml \
    device/samsung/gtactivexl/configs/permissions/default-permissions-t545-asi.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/default-permissions/default-permissions-t545-asi.xml

# "Sfondo e stile" Pixel (personalizzazione schermata di blocco, colori, sfondi) + orologi Pixel.
# Solo selettore, stub temi e sfondi Pixel: niente sfondi AI/emoji/live/Magic Portrait (pesanti, pensati per Tensor).
# Niente SystemUIOverlayThemePicker: punta a Magic Portrait, che non includiamo.
PRODUCT_SOONG_NAMESPACES += \
    vendor/pixel/themepicker/common \
    vendor/pixel/clocks/common
PRODUCT_PACKAGES += \
    WallpaperPickerGoogleRelease \
    PixelThemesStub2025 \
    PixelWallpapers2025 \
    FrameworkOverlayThemePicker \
    PixelLauncherOverlayThemePicker \
    SettingsOverlayThemePicker
PRODUCT_COPY_FILES += \
    vendor/pixel/themepicker/prebuilt/etc/hiddenapi-package-whitelist-themepicker.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/sysconfig/hiddenapi-package-whitelist-themepicker.xml \
    vendor/pixel/themepicker/prebuilt/etc/sysconfig-themepicker.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/sysconfig/sysconfig-themepicker.xml \
    device/samsung/gtactivexl/configs/permissions/privapp-permissions-t545-wallpaper.xml:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/permissions/privapp-permissions-t545-wallpaper.xml
# Orologi: plugin di SystemUI firmati con la nostra chiave platform + overlay con l'elenco dei plugin ammessi
$(call inherit-product, vendor/pixel/clocks/common/common-vendor.mk)
PRODUCT_PACKAGES += SystemUIResPixelClocks

# App Google al posto di Calcolatrice, Orologio ed Etar di LineageOS (overrides nell'Android.bp di prebuilt-pixel).
# Si aggiornano dal Play Store. Gmail/Keep/Documenti restano solo dal Play Store.
PRODUCT_PACKAGES += \
    CalculatorGooglePrebuilt_85006267 \
    PrebuiltDeskClockGoogle_76042511 \
    CalendarGooglePrebuilt
PRODUCT_COPY_FILES += \
    device/samsung/gtactivexl/configs/permissions/default-permissions-t545-deskclock.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/default-permissions/default-permissions-t545-deskclock.xml

# Animazione di avvio nostra (originale: quattro punti nei colori Google), generata da scripts/bootanim/gen-bootanimation.py.
# LineageOS la usa al posto della sua tramite la variabile ufficiale TARGET_BOOTANIMATION (prebuilt_file del
# genrule gen-bootanimation.zip in vendor/lineage/bootanimation): stesso modulo, nessun file doppio.
TARGET_BOOTANIMATION := device/samsung/gtactivexl/bootanimation/bootanimation.zip

# Flag "Pixel experience" (solo dichiarazioni di funzione, come i pixel_experience_20xx.xml di PixelOS): senza, ASI manda
# ad At a Glance solo la scheda della data (niente meteo/eventi) [I].
PRODUCT_COPY_FILES += \
    device/samsung/gtactivexl/configs/sysconfig/t545-pixel-experience.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/sysconfig/t545-pixel-experience.xml
