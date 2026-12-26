#!/system/bin/sh
# KernelSU Manager "Action" button: verify active Google Sans font mount status.

echo "=== Google Sans (Android 17) Status ==="
echo "Android SDK: $(getprop ro.build.version.sdk) (Release: $(getprop ro.build.version.release))"
echo "Build: $(getprop ro.build.fingerprint)"
echo ""

if [ -L /system/fonts/Roboto-Regular.ttf ]; then
    TARGET=$(readlink /system/fonts/Roboto-Regular.ttf)
    echo "[OK] /system/fonts/Roboto-Regular.ttf -> $TARGET"
else
    echo "[WARN] /system/fonts/Roboto-Regular.ttf is NOT a symlink (overlay may not be mounted!)"
fi

if [ -f /system/fonts/Font.ttf ]; then
    echo "[OK] /system/fonts/Font.ttf is present"
else
    echo "[WARN] /system/fonts/Font.ttf is missing"
fi

if [ -f /system/etc/font_fallback.xml ]; then
    if grep -q "GoogleSans-KSU-Start" /system/etc/font_fallback.xml 2>/dev/null; then
        echo "[OK] /system/etc/font_fallback.xml is patched."
    else
        echo "[WARN] /system/etc/font_fallback.xml does not contain GoogleSans-KSU marker."
    fi
fi

if [ -f /system/etc/fonts.xml ]; then
    if grep -q "GoogleSans-KSU-Start" /system/etc/fonts.xml 2>/dev/null; then
        echo "[OK] /system/etc/fonts.xml is patched."
    else
        echo "[WARN] /system/etc/fonts.xml does not contain GoogleSans-KSU marker."
    fi
fi

echo ""
echo "Font files on /system/fonts:"
ls -lh /system/fonts/Font.ttf /system/fonts/Roboto-Regular.ttf /system/fonts/DroidSans.ttf /system/fonts/RobotoStatic-Regular.ttf 2>/dev/null || true

echo ""
echo "Active mounts:"
grep -E " /system/fonts | /product/fonts |font_fallback\.xml|fonts\.xml" /proc/mounts 2>/dev/null || true

if [ -f /dev/.gs_mount.log ]; then
    echo ""
    echo "post-mount log:"
    cat /dev/.gs_mount.log
fi
