# SPDX-License-Identifier: Apache-2.0
# Pixel style taken from PixelOS (sounds, launcher, Wallpaper & style, clocks, At a Glance) (gitlab.com/PixelOS-AOSP, branch seventeen).
# The repositories are downloaded by prepare-los24.sh into vendor/pixel/{sounds,launcher,themepicker,clocks}.
# Their products/*.mk require WITH_GMS=true: the pieces are picked by hand here.

# Font: no PixelOS gsans. LineageOS 24 already has Google Sans Flex (overlay font.googlesansflex active)
# and already installs its fonts_customization.xml: the PixelOS copy makes the build fail (duplicate target).

# Pixel sounds: only ringtones, notifications and alarms (names differ from AOSP) + Google ringtone picker.
# No media/audio/ui: same names as the AOSP system sounds, same conflict as the font.
T545_PIXEL_SND := vendor/pixel/sounds/common/proprietary/product/media/audio
PRODUCT_SOONG_NAMESPACES += vendor/pixel/sounds/common
PRODUCT_COPY_FILES += $(foreach d,alarms notifications ringtones,$(foreach f,$(notdir $(wildcard $(T545_PIXEL_SND)/$(d)/*.ogg)),$(T545_PIXEL_SND)/$(d)/$(f):$(TARGET_COPY_OUT_PRODUCT)/media/audio/$(d)/$(f)))
# No ro.config.ringtone/notification_sound/alarm_alert: LineageOS already sets them and Android 17
# stops the build on duplicate properties. Pixel sounds can be picked in Settings > Sound.
PRODUCT_PACKAGES += \
    SoundPickerPrebuilt_33000242 \
    FrameworkPixelSounds \
    SettingsPixelSounds

# Pixel Launcher, tablet version (replaces Trebuchet, also as the Recents screen).
# Privileged permissions: Google's full list (configs/permissions), not PixelOS's reduced one.
# PixelOS's PixelLauncherOverlay is left out: it sets Lineage's wallpaper picker and would conflict
# with PixelLauncherOverlayThemePicker (same priority).
PRODUCT_SOONG_NAMESPACES += vendor/pixel/launcher/common
PRODUCT_PACKAGES += \
    NexusLauncherReleaseTablet \
    FrameworkPixellauncher \
    SystemUIPixellauncher
PRODUCT_COPY_FILES += \
    vendor/pixel/launcher/prebuilt/etc/preinstalled-packages-product-pixel_launcher.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/sysconfig/preinstalled-packages-product-pixel_launcher.xml \
    device/samsung/gtactivexl/configs/permissions/privapp-permissions-t545-nexuslauncher.xml:$(TARGET_COPY_OUT_SYSTEM_EXT)/etc/permissions/privapp-permissions-t545-nexuslauncher.xml

# "At a Glance" (date, weather, events at the top): Android System Intelligence + Pixel Weather app.
# ASI: APK from gms-17 (Git LFS) in device/samsung/gtactivexl/prebuilt-pixel, downloaded by pixel-los24.sh.
# Weather: from the launcher repo (namespace already included above).
PRODUCT_PACKAGES += \
    DeviceIntelligenceNetworkPrebuiltAstrea \
    DevicePersonalizationAiAiPrebuiltPixel2025 \
    WeatherPixelPrebuilt_10006113
PRODUCT_COPY_FILES += \
    vendor/pixel/launcher/common/proprietary/product/etc/default-permissions/default-permissions_pixelweather.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/default-permissions/default-permissions_pixelweather.xml \
    device/samsung/gtactivexl/configs/permissions/privapp-permissions-t545-pixel-product.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/permissions/privapp-permissions-t545-pixel-product.xml \
    device/samsung/gtactivexl/configs/permissions/default-permissions-t545-asi.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/default-permissions/default-permissions-t545-asi.xml

# Pixel "Wallpaper & style" (lock screen customization, colors, wallpapers) + Pixel clocks.
# Only the picker, theme stub and Pixel wallpapers: no AI/emoji/live/Magic Portrait wallpapers (heavy, meant for Tensor).
# No SystemUIOverlayThemePicker: it points to Magic Portrait, which is not included.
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
# Clocks: SystemUI plugins signed with the build's platform key + overlay with the list of allowed plugins
$(call inherit-product, vendor/pixel/clocks/common/common-vendor.mk)
PRODUCT_PACKAGES += SystemUIResPixelClocks

# Google apps instead of LineageOS's Calculator, Clock, Etar, Glimpse (Gallery) and Messaging
# (overrides in prebuilt-pixel's Android.bp), plus Files by Google and Google Contacts (no LineageOS
# counterpart installed on this tablet; DocumentsUI stays, it is the system file picker).
# They update from the Play Store. Gmail/Keep/Docs/Chrome stay Play Store only.
PRODUCT_PACKAGES += \
    CalculatorGooglePrebuilt_85006267 \
    PrebuiltDeskClockGoogle_76042511 \
    CalendarGooglePrebuilt \
    Photos \
    PrebuiltBugle \
    FilesPrebuilt \
    GoogleContacts
PRODUCT_COPY_FILES += \
    device/samsung/gtactivexl/configs/permissions/default-permissions-t545-deskclock.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/default-permissions/default-permissions-t545-deskclock.xml

# Custom boot animation (original: four dots in the Google colors), generated by scripts/bootanim/gen-bootanimation.py.
# LineageOS uses it instead of its own via the official TARGET_BOOTANIMATION variable (prebuilt_file of the
# gen-bootanimation.zip genrule in vendor/lineage/bootanimation): same module, no duplicate file.
TARGET_BOOTANIMATION := device/samsung/gtactivexl/bootanimation/bootanimation.zip

# "Pixel experience" flags (feature declarations only, like PixelOS's pixel_experience_20xx.xml): ASI uses them to
# enable Pixel features such as the At a Glance cards.
PRODUCT_COPY_FILES += \
    device/samsung/gtactivexl/configs/sysconfig/t545-pixel-experience.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/sysconfig/t545-pixel-experience.xml
