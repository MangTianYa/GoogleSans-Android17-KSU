#!/system/bin/sh
# Fallback self-mounter for KernelSU when no mounting metamodule
# (e.g. meta-overlayfs / Hybrid Mount) mounted the module's files.
# Runs at post-mount stage (after metamount.sh, before Zygote starts).

MODDIR=${0%/*}
LOG="/dev/.gs_mount.log"
BB="/data/adb/ksu/bin/busybox"
[ -x "$BB" ] || BB=""

# If our main font is already visible via a metamodule / Magisk / Magic Mount, do nothing.
[ -e /system/fonts/Font.ttf ] && exit 0

: > "$LOG"
chmod 0600 "$LOG" 2>/dev/null || true

log() {
    printf '%s\n' "$1" >> "$LOG"
}

run_mount() {
    if [ -n "$BB" ]; then
        "$BB" mount "$@" 2>>"$LOG"
    else
        mount "$@" 2>>"$LOG"
    fi
}

run_umount() {
    if [ -n "$BB" ]; then
        "$BB" umount "$@" 2>>"$LOG"
    else
        umount "$@" 2>>"$LOG"
    fi
}

magic_mount_dir() {
    local SRC="$1"
    local DST="$2"
    local ORIG="/dev/.gs_orig_$(printf '%s' "$DST" | tr '/' '_')"
    local item base

    [ -d "$SRC" ] || return 0
    [ -d "$DST" ] || return 0

    log "[magic_mount] $SRC -> $DST"
    rm -rf "$ORIG" 2>/dev/null || true
    mkdir -p "$ORIG"

    if ! run_mount --bind "$DST" "$ORIG"; then
        log "[magic_mount] ERROR: bind $DST -> $ORIG failed"
        rmdir "$ORIG" 2>/dev/null || true
        return 1
    fi

    if ! run_mount -t tmpfs -o mode=0755 tmpfs "$DST"; then
        log "[magic_mount] ERROR: tmpfs mount on $DST failed"
        run_umount "$ORIG" || true
        rmdir "$ORIG" 2>/dev/null || true
        return 1
    fi
    chcon u:object_r:system_file:s0 "$DST" 2>/dev/null || true

    # Preserve all stock entries not overridden by module
    for item in "$ORIG"/*; do
        [ -e "$item" ] || [ -L "$item" ] || continue
        base="${item##*/}"
        if [ -e "$SRC/$base" ] || [ -L "$SRC/$base" ]; then
            continue
        fi
        if [ -L "$item" ]; then
            ln -s "$(readlink "$item")" "$DST/$base"
            chcon -h u:object_r:system_file:s0 "$DST/$base" 2>/dev/null || true
        elif [ -d "$item" ]; then
            mkdir -p "$DST/$base"
            chmod 0755 "$DST/$base"
            chcon --reference="$item" "$DST/$base" 2>/dev/null || chcon u:object_r:system_file:s0 "$DST/$base" 2>/dev/null || true
            run_mount --bind "$item" "$DST/$base" || true
        else
            : > "$DST/$base"
            chmod 0644 "$DST/$base"
            chcon --reference="$item" "$DST/$base" 2>/dev/null || chcon u:object_r:system_file:s0 "$DST/$base" 2>/dev/null || true
            run_mount --bind "$item" "$DST/$base" || true
        fi
    done

    # Apply module files and symlinks
    for item in "$SRC"/*; do
        [ -e "$item" ] || [ -L "$item" ] || continue
        base="${item##*/}"
        if [ -L "$item" ]; then
            ln -s "$(readlink "$item")" "$DST/$base"
            chcon -h u:object_r:system_file:s0 "$DST/$base" 2>/dev/null || true
        elif [ -f "$item" ]; then
            cp -f "$item" "$DST/$base"
            chmod 0644 "$DST/$base"
            chcon --reference="$item" "$DST/$base" 2>/dev/null || chcon u:object_r:system_file:s0 "$DST/$base" 2>/dev/null || true
        fi
    done

    run_umount -l "$ORIG" || true
    rmdir "$ORIG" 2>/dev/null || true
    log "[magic_mount] Done: $DST"
}

mount_font_dir() {
    local SRC="$1"
    local DST="$2"
    local CHECK_ITEM="$3"
    [ -d "$SRC" ] || return 0
    [ -d "$DST" ] || return 0

    # Try OverlayFS first (works when lowerdir fs supports overlayfs)
    run_mount -t overlay KSU -o "lowerdir=$SRC:$DST" "$DST" || \
        run_mount -t overlay overlay -o "lowerdir=$SRC:$DST" "$DST" || true

    if [ -n "$CHECK_ITEM" ] && { [ -e "$DST/$CHECK_ITEM" ] || [ -L "$DST/$CHECK_ITEM" ]; }; then
        log "[overlayfs] Mounted $DST"
        return 0
    fi

    log "[overlayfs] Fallback to tmpfs magic mount for $DST"
    magic_mount_dir "$SRC" "$DST"
}

bind_file() {
    local SRC="$1"
    local DST="$2"
    [ -f "$SRC" ] || return 0
    [ -f "$DST" ] || return 0
    if run_mount --bind "$SRC" "$DST"; then
        log "[bind] $SRC -> $DST"
    else
        log "[bind] FAILED: $SRC -> $DST"
    fi
}

log "=== GoogleSans post-mount start (BB=${BB:-system}) ==="

# 1. Mount font directories
mount_font_dir "$MODDIR/system/fonts" /system/fonts "Font.ttf"

if [ -d "$MODDIR/product/fonts" ] && [ -d /product/fonts ]; then
    first_prod=$(ls "$MODDIR/product/fonts" 2>/dev/null | head -n 1)
    mount_font_dir "$MODDIR/product/fonts" /product/fonts "$first_prod"
elif [ -d "$MODDIR/system/product/fonts" ] && [ -d /system/product/fonts ]; then
    first_prod=$(ls "$MODDIR/system/product/fonts" 2>/dev/null | head -n 1)
    mount_font_dir "$MODDIR/system/product/fonts" /system/product/fonts "$first_prod"
fi

# 2. Bind-mount patched XML configs (avoids covering unrelated sub-mounts in /etc)
for xml in font_fallback.xml fonts.xml fonts_slate.xml fonts_base.xml; do
    bind_file "$MODDIR/system/etc/$xml" "/system/etc/$xml"
done

for xml in fonts_customization.xml; do
    if [ -f "$MODDIR/product/etc/$xml" ] && [ -f "/product/etc/$xml" ]; then
        bind_file "$MODDIR/product/etc/$xml" "/product/etc/$xml"
    elif [ -f "$MODDIR/system/product/etc/$xml" ] && [ -f "/system/product/etc/$xml" ]; then
        bind_file "$MODDIR/system/product/etc/$xml" "/system/product/etc/$xml"
    fi
done

for xml in fonts_base.xml fonts_ule.xml fonts_customization.xml; do
    if [ -f "$MODDIR/system_ext/etc/$xml" ] && [ -f "/system_ext/etc/$xml" ]; then
        bind_file "$MODDIR/system_ext/etc/$xml" "/system_ext/etc/$xml"
    elif [ -f "$MODDIR/system/system_ext/etc/$xml" ] && [ -f "/system/system_ext/etc/$xml" ]; then
        bind_file "$MODDIR/system/system_ext/etc/$xml" "/system/system_ext/etc/$xml"
    fi
done
