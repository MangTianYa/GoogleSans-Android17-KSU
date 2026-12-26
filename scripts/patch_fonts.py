#!/usr/bin/env python3
"""
Prepare Google Sans Flex, Google Sans, and Roboto fallback fonts
for Android 17 KernelSU module.
"""

import argparse
import os
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont


def rename_family(font: TTFont, family: str, ps_name: str, unique_id: str) -> None:
    name_table = font["name"]
    renames = {
        1: family,
        2: "Regular",
        3: unique_id,
        4: f"{family} Regular",
        6: ps_name,
        16: family,
        17: "Regular",
    }
    for rec in name_table.names:
        if rec.nameID in renames and rec.platformID in (0, 1, 3):
            new_val = renames[rec.nameID]
            if rec.platformID == 1:
                rec.string = new_val.encode("mac_roman")
            else:
                rec.string = new_val.encode("utf-16-be")


def build_main_font(src: str, dst: str) -> None:
    font = TTFont(src)
    n_cmap = len(font.getBestCmap())
    version = f"{font['head'].fontRevision:.3f}"
    rename_family(
        font,
        family="Roboto",
        ps_name="Roboto-Regular",
        unique_id=f"{version};GOOG;Roboto-Regular",
    )
    font.save(dst)

    chk = TTFont(dst)
    assert chk["name"].getDebugName(1) == "Roboto"
    assert chk["name"].getDebugName(6) == "Roboto-Regular"
    assert len(chk.getBestCmap()) == n_cmap
    axes = [a.axisTag for a in chk["fvar"].axes]
    print(f"[OK] Main font -> {dst} ({os.path.getsize(dst)} B, glyphs={n_cmap}, axes={axes})")


def build_gsans_fallback(src: str, dst: str) -> None:
    font = TTFont(src)
    n_cmap = len(font.getBestCmap())
    inst = instantiateVariableFont(font, {"GRAD": 0})
    inst.save(dst)

    chk = TTFont(dst)
    assert chk["name"].getDebugName(6) == "GoogleSans-Regular"
    assert len(chk.getBestCmap()) == n_cmap
    axes = [a.axisTag for a in chk["fvar"].axes]
    print(f"[OK] Cyrillic/Greek fallback -> {dst} ({os.path.getsize(dst)} B, glyphs={n_cmap}, axes={axes})")


def build_roboto_fallback(src: str, dst: str) -> None:
    font = TTFont(src)
    n_cmap = len(font.getBestCmap())
    inst = instantiateVariableFont(font, {"wdth": 100})
    version = f"{inst['head'].fontRevision:.3f}"
    rename_family(
        inst,
        family="RobotoFB",
        ps_name="RobotoFB-Regular",
        unique_id=f"{version};GOOG;RobotoFB-Regular",
    )
    inst.save(dst)

    chk = TTFont(dst)
    assert chk["name"].getDebugName(1) == "RobotoFB"
    assert chk["name"].getDebugName(6) == "RobotoFB-Regular"
    assert len(chk.getBestCmap()) == n_cmap
    axes = [a.axisTag for a in chk["fvar"].axes]
    print(f"[OK] Safety-net fallback -> {dst} ({os.path.getsize(dst)} B, glyphs={n_cmap}, axes={axes})")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--flex", required=True, help="Path to GoogleSansFlex-Regular.ttf")
    parser.add_argument("--gsans", required=True, help="Path to GoogleSans[GRAD,opsz,wght].ttf")
    parser.add_argument("--roboto", required=True, help="Path to Roboto[ital,wdth,wght].ttf")
    parser.add_argument("--out-dir", required=True, help="Output directory (system/fonts)")
    args = parser.parse_args()

    os.makedirs(args.out_dir, exist_ok=True)
    build_main_font(args.flex, os.path.join(args.out_dir, "Font.ttf"))
    build_gsans_fallback(args.gsans, os.path.join(args.out_dir, "DroidSans.ttf"))
    build_roboto_fallback(args.roboto, os.path.join(args.out_dir, "RobotoStatic-Regular.ttf"))


if __name__ == "__main__":
    main()
