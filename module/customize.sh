#!/system/bin/sh
# Google Sans Flex for Android 17 — KernelSU / APatch / Magisk installer

ui_print "- Checking environment..."
if [ -n "$API" ] && [ "$API" -lt 35 ]; then
    ui_print "! Warning: Optimized for Android 15-17 (API 35+); detected API $API."
else
    ui_print "- Android SDK API: ${API:-unknown}"
fi

if [ "$KSU" = "true" ]; then
    ui_print "- Root manager: KernelSU (${KSU_VER:-unknown})"
    if [ ! -e /data/adb/metamodule ] && [ ! -e /data/adb/ksu/modules.img ]; then
        ui_print "- No metamodule detected: built-in OverlayFS fallback"
        ui_print "  (post-mount.sh) will handle mounting automatically."
    fi
elif [ "$APATCH" = "true" ]; then
    ui_print "- Root manager: APatch"
else
    ui_print "- Root manager: Magisk / compatible"
fi

if [ ! -f "$MODPATH/common/patch_xml.sh" ]; then
    abort "! Missing $MODPATH/common/patch_xml.sh"
fi
. "$MODPATH/common/patch_xml.sh"

FONT_DIR="$MODPATH/system/fonts"
[ -f "$FONT_DIR/Font.ttf" ] || abort "! Missing main font Font.ttf"
[ -f "$FONT_DIR/DroidSans.ttf" ] || abort "! Missing fallback font DroidSans.ttf"
[ -f "$FONT_DIR/RobotoStatic-Regular.ttf" ] || abort "! Missing safety-net font RobotoStatic-Regular.ttf"

ui_print "- Creating font compatibility symlinks..."
ROBOTO_ALIASES="
Roboto-Regular.ttf
Roboto-Italic.ttf
Roboto-Thin.ttf
Roboto-ThinItalic.ttf
Roboto-Light.ttf
Roboto-LightItalic.ttf
Roboto-Medium.ttf
Roboto-MediumItalic.ttf
Roboto-Bold.ttf
Roboto-BoldItalic.ttf
Roboto-Black.ttf
Roboto-BlackItalic.ttf
RobotoCondensed-Regular.ttf
RobotoCondensed-Italic.ttf
RobotoCondensed-Light.ttf
RobotoCondensed-LightItalic.ttf
RobotoCondensed-Medium.ttf
RobotoCondensed-MediumItalic.ttf
RobotoCondensed-Bold.ttf
RobotoCondensed-BoldItalic.ttf
RobotoFlex-Regular.ttf
Regular.ttf
Medium.ttf
Bold.ttf
BoldItalic.ttf
MediumItalic.ttf
Black.ttf
BlackItalic.ttf
DroidSans-Bold.ttf
DroidSansFallback.ttf
ProductSans-Regular.ttf
ProductSans-Italic.ttf
ProductSans-Light.ttf
ProductSans-LightItalic.ttf
ProductSans-Thin.ttf
ProductSans-ThinItalic.ttf
GoogleSans-Regular.ttf
GoogleSans-Italic.ttf
GoogleSans-Medium.ttf
GoogleSans-MediumItalic.ttf
GoogleSans-Bold.ttf
GoogleSans-BoldItalic.ttf
GoogleSansText-Regular.ttf
GoogleSansText-Italic.ttf
GoogleSansText-Medium.ttf
GoogleSansText-MediumItalic.ttf
GoogleSansText-Bold.ttf
GoogleSansText-BoldItalic.ttf
GoogleSansFlex-Regular.ttf
"

for f in $ROBOTO_ALIASES; do
    ln -sf Font.ttf "$FONT_DIR/$f"
done

# OEM sans-serif font files (only symlink if present in stock /system/fonts,
# intentionally excluding CJK-bundled MiSansVF* so Chinese fallback remains intact)
for oem_font in SysSans-En-Regular.ttf SysFont-Regular.ttf SysFont-Static-Regular.ttf; do
    if [ -e "/system/fonts/$oem_font" ]; then
        ln -sf Font.ttf "$FONT_DIR/$oem_font"
    fi
done

# Pixel / AOSP /product/fonts GoogleSans* overrides (skip Clock fonts!)
PROD_FONT_DIR=""
if [ -d /product/fonts ]; then
    PROD_FONT_DIR="/product/fonts"
elif [ -d /system/product/fonts ]; then
    PROD_FONT_DIR="/system/product/fonts"
fi

if [ -n "$PROD_FONT_DIR" ]; then
    for pf in "$PROD_FONT_DIR"/GoogleSans*.ttf "$PROD_FONT_DIR"/ProductSans*.ttf; do
        [ -e "$pf" ] || continue
        base="${pf##*/}"
        case "$base" in
            *Clock*|*clock*) continue ;;
        esac
        mkdir -p "$MODPATH/system/product/fonts"
        ln -sf /system/fonts/Font.ttf "$MODPATH/system/product/fonts/$base"
    done
fi

# Backup clean stock XMLs per build fingerprint so upgrades re-patch cleanly
ORIG_CACHE="/data/adb/google_sans_a17_orig"
BUILD_FP="$(getprop ro.build.fingerprint)"
CACHED_FP=""
[ -f "$ORIG_CACHE/fingerprint" ] && CACHED_FP="$(cat "$ORIG_CACHE/fingerprint" 2>/dev/null)"

if [ "$CACHED_FP" != "$BUILD_FP" ]; then
    rm -rf "$ORIG_CACHE"
    mkdir -p "$ORIG_CACHE"
    printf '%s\n' "$BUILD_FP" > "$ORIG_CACHE/fingerprint"
fi

get_clean_source() {
    local SYS_PATH="$1"
    local ALT_PATH="$2"
    local REAL_SRC=""
    if [ -f "$SYS_PATH" ]; then
        REAL_SRC="$SYS_PATH"
    elif [ -n "$ALT_PATH" ] && [ -f "$ALT_PATH" ]; then
        REAL_SRC="$ALT_PATH"
    else
        return 1
    fi

    local CACHE_FILE="$ORIG_CACHE$SYS_PATH"
    if [ -f "$CACHE_FILE" ]; then
        echo "$CACHE_FILE"
        return 0
    fi

    # Only cache if it doesn't contain our patch marker
    if ! grep -q "GoogleSans-KSU-Start" "$REAL_SRC" 2>/dev/null; then
        mkdir -p "${CACHE_FILE%/*}"
        cp -f "$REAL_SRC" "$CACHE_FILE"
        echo "$CACHE_FILE"
    else
        echo "$REAL_SRC"
    fi
}

apply_xml_context() {
    local SRC="$1"
    local DST="$2"
    local FALLBACK_CTX="${3:-u:object_r:system_file:s0}"
    chown 0:0 "$DST" 2>/dev/null || true
    chmod 0644 "$DST" 2>/dev/null || true
    if [ -e "$SRC" ]; then
        chcon --reference="$SRC" "$DST" 2>/dev/null || chcon "$FALLBACK_CTX" "$DST" 2>/dev/null || chcon u:object_r:system_file:s0 "$DST" 2>/dev/null || true
    else
        chcon "$FALLBACK_CTX" "$DST" 2>/dev/null || chcon u:object_r:system_file:s0 "$DST" 2>/dev/null || true
    fi
}

ui_print "- Patching system font XML configurations..."

if SRC_FALLBACK=$(get_clean_source "/system/etc/font_fallback.xml" ""); then
    ui_print "  * Patching /system/etc/font_fallback.xml"
    patch_android_font_xml "$SRC_FALLBACK" "$MODPATH/system/etc/font_fallback.xml" "fallback"
    apply_xml_context "/system/etc/font_fallback.xml" "$MODPATH/system/etc/font_fallback.xml" "u:object_r:system_font_fallback_file:s0"
fi

if SRC_FONTS=$(get_clean_source "/system/etc/fonts.xml" ""); then
    ui_print "  * Patching /system/etc/fonts.xml"
    patch_android_font_xml "$SRC_FONTS" "$MODPATH/system/etc/fonts.xml" "legacy"
    apply_xml_context "/system/etc/fonts.xml" "$MODPATH/system/etc/fonts.xml" "u:object_r:system_file:s0"
fi

# OEM customization XMLs
for cust_rel in \
    "/system/product/etc/fonts_customization.xml|/product/etc/fonts_customization.xml" \
    "/system/system_ext/etc/fonts_customization.xml|/system_ext/etc/fonts_customization.xml"; do
    sys_p="${cust_rel%%|*}"
    alt_p="${cust_rel##*|}"
    if SRC_CUST=$(get_clean_source "$sys_p" "$alt_p"); then
        ui_print "  * Patching $sys_p"
        patch_customization_xml "$SRC_CUST" "$MODPATH$sys_p"
        REF_P="$sys_p"; [ -e "$alt_p" ] && REF_P="$alt_p"
        apply_xml_context "$REF_P" "$MODPATH$sys_p" "u:object_r:system_file:s0"
    fi
done

for oem_rel in \
    "/system/system_ext/etc/fonts_base.xml|/system_ext/etc/fonts_base.xml" \
    "/system/system_ext/etc/fonts_ule.xml|/system_ext/etc/fonts_ule.xml" \
    "/system/etc/fonts_slate.xml|" \
    "/system/etc/fonts_base.xml|"; do
    sys_p="${oem_rel%%|*}"
    alt_p="${oem_rel##*|}"
    if SRC_OEM=$(get_clean_source "$sys_p" "$alt_p"); then
        ui_print "  * Patching $sys_p"
        MODE="legacy"
        grep -q "supportedAxes=" "$SRC_OEM" 2>/dev/null && MODE="fallback"
        patch_android_font_xml "$SRC_OEM" "$MODPATH$sys_p" "$MODE"
        REF_P="$sys_p"; [ -n "$alt_p" ] && [ -e "$alt_p" ] && REF_P="$alt_p"
        apply_xml_context "$REF_P" "$MODPATH$sys_p" "u:object_r:system_file:s0"
    fi
done

# Permissions and SELinux contexts for fonts & scripts
ui_print "- Setting permissions and SELinux contexts..."
for dir_path in "$MODPATH/system" "$MODPATH/system/fonts" "$MODPATH/system/etc" "$MODPATH/system/product" "$MODPATH/system/product/fonts" "$MODPATH/system/product/etc" "$MODPATH/system/system_ext" "$MODPATH/system/system_ext/etc"; do
    if [ -d "$dir_path" ]; then
        chown 0:0 "$dir_path" 2>/dev/null || true
        chmod 0755 "$dir_path" 2>/dev/null || true
        chcon u:object_r:system_file:s0 "$dir_path" 2>/dev/null || true
    fi
done

for font_entry in "$FONT_DIR"/* "$MODPATH/system/product/fonts"/*; do
    [ -e "$font_entry" ] || [ -L "$font_entry" ] || continue
    if [ -L "$font_entry" ]; then
        chown -h 0:0 "$font_entry" 2>/dev/null || true
        chcon -h u:object_r:system_file:s0 "$font_entry" 2>/dev/null || true
    else
        chown 0:0 "$font_entry" 2>/dev/null || true
        chmod 0644 "$font_entry" 2>/dev/null || true
        chcon u:object_r:system_file:s0 "$font_entry" 2>/dev/null || true
    fi
done

for sh_file in "$MODPATH/post-fs-data.sh" "$MODPATH/post-mount.sh" "$MODPATH/action.sh" "$MODPATH/uninstall.sh" "$MODPATH/common/patch_xml.sh"; do
    [ -f "$sh_file" ] && chmod 0755 "$sh_file" 2>/dev/null || true
done

ui_print "- Google Sans (Android 17) installation complete! Please reboot."
