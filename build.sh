#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOD_DIR="$ROOT_DIR/module"
CACHE_DIR="$ROOT_DIR/build_cache"
RAW_OUT_ZIP="${1:-$ROOT_DIR/GoogleSans-Flex-Android17-KSU.zip}"
mkdir -p "$(dirname "$RAW_OUT_ZIP")"
OUT_ZIP="$(cd "$(dirname "$RAW_OUT_ZIP")" && pwd)/$(basename "$RAW_OUT_ZIP")"

GSF_URL="https://github.com/googlefonts/googlesans-flex/releases/download/v6.000/GoogleSansFlex-v6.000.Android.zip"
GS_URL="https://github.com/googlefonts/googlesans/releases/download/v14.000/GoogleSans-v14.000.zip"
ROBOTO_URL="https://github.com/googlefonts/roboto-3-classic/releases/download/v3.016/Roboto_v3.016.zip"

mkdir -p "$MOD_DIR/system/fonts"

if [[ ! -f "$MOD_DIR/system/fonts/Font.ttf" ]] || \
   [[ ! -f "$MOD_DIR/system/fonts/DroidSans.ttf" ]] || \
   [[ ! -f "$MOD_DIR/system/fonts/RobotoStatic-Regular.ttf" ]]; then
    echo "Downloading official upstream fonts..."
    mkdir -p "$CACHE_DIR"

    if [[ ! -f "$CACHE_DIR/GoogleSansFlex-Regular.ttf" ]]; then
        curl -fsSL "$GSF_URL" -o "$CACHE_DIR/gsf.zip"
        unzip -oq "$CACHE_DIR/gsf.zip" "GoogleSansFlex-Regular.ttf" -d "$CACHE_DIR"
    fi

    if [[ ! -f "$CACHE_DIR/build/GoogleSans/android/variable/GoogleSans[GRAD,opsz,wght].ttf" ]]; then
        curl -fsSL "$GS_URL" -o "$CACHE_DIR/gs.zip"
        python3 -c "
import zipfile
with zipfile.ZipFile('$CACHE_DIR/gs.zip') as z:
    z.extract('build/GoogleSans/android/variable/GoogleSans[GRAD,opsz,wght].ttf', '$CACHE_DIR')
"
    fi

    if [[ ! -f "$CACHE_DIR/android/Roboto[ital,wdth,wght].ttf" ]]; then
        curl -fsSL "$ROBOTO_URL" -o "$CACHE_DIR/roboto.zip"
        python3 -c "
import zipfile
with zipfile.ZipFile('$CACHE_DIR/roboto.zip') as z:
    z.extract('android/Roboto[ital,wdth,wght].ttf', '$CACHE_DIR')
"
    fi

    echo "Patching fonts..."
    python3 "$ROOT_DIR/scripts/patch_fonts.py" \
        --flex "$CACHE_DIR/GoogleSansFlex-Regular.ttf" \
        --gsans "$CACHE_DIR/build/GoogleSans/android/variable/GoogleSans[GRAD,opsz,wght].ttf" \
        --roboto "$CACHE_DIR/android/Roboto[ital,wdth,wght].ttf" \
        --out-dir "$MOD_DIR/system/fonts"
fi

chmod 0755 "$MOD_DIR/customize.sh" "$MOD_DIR/post-fs-data.sh" "$MOD_DIR/post-mount.sh" "$MOD_DIR/action.sh" "$MOD_DIR/uninstall.sh" "$MOD_DIR/common/patch_xml.sh"
chmod 0755 "$MOD_DIR/META-INF/com/google/android/update-binary"

rm -f "$OUT_ZIP"
(
    cd "$MOD_DIR"
    zip -r9 "$OUT_ZIP" . -x "*.DS_Store" -x "*/.DS_Store"
)

(
    cd "$(dirname "$OUT_ZIP")"
    sha256sum "$(basename "$OUT_ZIP")" > "$(dirname "$OUT_ZIP")/SHA256SUMS.txt"
)

echo "Built KernelSU module ZIP: $OUT_ZIP ($(du -h "$OUT_ZIP" | cut -f1))"
