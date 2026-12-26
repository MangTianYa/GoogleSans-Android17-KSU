#!/system/bin/sh
# Runs in post-fs-data (before mounting).
# For non-image mount backends (Magic Mount / Magisk / APatch), auto-refresh
# patched XMLs if an OTA update changed ro.build.fingerprint.
# When KernelSU meta-overlayfs (ext4 image) is active, modules.img is not
# mounted yet at this stage, so exit early.

MODDIR=${0%/*}
MODID=${MODDIR##*/}

if [ -L /data/adb/metamodule ]; then
    META_TARGET=$(readlink -f /data/adb/metamodule 2>/dev/null)
    case "$META_TARGET" in
        *meta-overlay*)
            exit 0
            ;;
    esac
fi

[ -f "$MODDIR/common/patch_xml.sh" ] || exit 0

ORIG_CACHE="/data/adb/google_sans_a17_orig"
BUILD_FP="$(getprop ro.build.fingerprint)"
CACHED_FP=""
[ -f "$ORIG_CACHE/fingerprint" ] && CACHED_FP="$(cat "$ORIG_CACHE/fingerprint" 2>/dev/null)"

# Nothing changed since install
[ "$CACHED_FP" = "$BUILD_FP" ] && exit 0

. "$MODDIR/common/patch_xml.sh"

rm -rf "$ORIG_CACHE"
mkdir -p "$ORIG_CACHE"
printf '%s\n' "$BUILD_FP" > "$ORIG_CACHE/fingerprint"

if [ -f /system/etc/font_fallback.xml ]; then
    patch_android_font_xml /system/etc/font_fallback.xml "$MODDIR/system/etc/font_fallback.xml" "fallback"
    chmod 0644 "$MODDIR/system/etc/font_fallback.xml"
    chcon --reference=/system/etc/font_fallback.xml "$MODDIR/system/etc/font_fallback.xml" 2>/dev/null || \
        chcon u:object_r:system_font_fallback_file:s0 "$MODDIR/system/etc/font_fallback.xml" 2>/dev/null || true
fi

if [ -f /system/etc/fonts.xml ]; then
    patch_android_font_xml /system/etc/fonts.xml "$MODDIR/system/etc/fonts.xml" "legacy"
    chmod 0644 "$MODDIR/system/etc/fonts.xml"
    chcon --reference=/system/etc/fonts.xml "$MODDIR/system/etc/fonts.xml" 2>/dev/null || \
        chcon u:object_r:system_file:s0 "$MODDIR/system/etc/fonts.xml" 2>/dev/null || true
fi
