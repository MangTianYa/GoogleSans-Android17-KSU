#!/usr/bin/env python3
"""
CI verification suite for GoogleSans-Android17-KSU:
1. POSIX sh syntax check on all module scripts
2. XML patcher verification on AOSP, HyperOS, and Pixel customization XMLs
3. Optional ZIP integrity & contents check
"""

import argparse
import os
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import zipfile

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOD_DIR = os.path.join(ROOT_DIR, "module")
PATCH_SH = os.path.join(MOD_DIR, "common", "patch_xml.sh")

SAMPLE_FALLBACK = """<?xml version="1.0" encoding="utf-8"?>
<familyset>
  <family name="sans-serif">
    <font supportedAxes="wght">
      Roboto-Regular.ttf
      <axis tag="wdth" stylevalue="100.0"/>
    </font>
    <font style="italic" supportedAxes="wght">
      Roboto-Regular.ttf
      <axis tag="wdth" stylevalue="100.0"/>
      <axis tag="ital" stylevalue="1.0"/>
    </font>
  </family>
  <family name="sans-serif-condensed">
    <font supportedAxes="wght">
      Roboto-Regular.ttf
      <axis tag="wdth" stylevalue="75.0"/>
    </font>
    <font style="italic" supportedAxes="wght">
      Roboto-Regular.ttf
      <axis tag="wdth" stylevalue="75.0"/>
      <axis tag="ital" stylevalue="1.0"/>
    </font>
  </family>
  <family name="serif">
    <font weight="400" style="normal">NotoSerif-Regular.ttf</font>
    <font weight="400" style="italic">NotoSerif-Italic.ttf<axis tag="ital" stylevalue="1.0"/></font>
  </family>
  <family lang="und-Arab">
    <font weight="400" style="normal">NotoNaskhArabic-Regular.ttf</font>
  </family>
  <family lang="zh-Hans">
    <font weight="400" style="normal" index="2">NotoSansCJK-Regular.ttc</font>
  </family>
  <alias name="sans-serif-medium" to="sans-serif" weight="500"/>
</familyset>
"""

SAMPLE_HYPEROS = """<?xml version="1.0" encoding="utf-8"?>
<familyset>
  <family name="sans-serif">
    <font supportedAxes="wght">
      MiSansVF.ttf
    </font>
    <font style="italic" supportedAxes="wght">
      MiSansVF.ttf
      <axis tag="ital" stylevalue="1"/>
    </font>
  </family>
  <family lang="zh-Hans">
    <font supportedAxes="wght">MiSansVF.ttf</font>
  </family>
</familyset>
"""

SAMPLE_CUST = """<?xml version="1.0" encoding="utf-8"?>
<fonts-modification version="1">
  <family customizationType="new-named-family" name="google-sans">
    <font weight="400" style="normal">GoogleSans-Regular.ttf</font>
    <font weight="400" style="italic">GoogleSans-Italic.ttf</font>
  </family>
  <family customizationType="new-named-family" name="google-sans-clock">
    <font weight="400" style="normal">GoogleSansClock-Regular.ttf</font>
    <font weight="400" style="italic">GoogleSansClock-Italic.ttf</font>
  </family>
</fonts-modification>
"""


def check_shell_scripts() -> None:
    scripts = [
        os.path.join(MOD_DIR, "customize.sh"),
        os.path.join(MOD_DIR, "post-fs-data.sh"),
        os.path.join(MOD_DIR, "post-mount.sh"),
        os.path.join(MOD_DIR, "action.sh"),
        os.path.join(MOD_DIR, "uninstall.sh"),
        PATCH_SH,
    ]
    for s in scripts:
        subprocess.check_call(["sh", "-n", s])
        print(f"[SH-OK] {os.path.relpath(s, ROOT_DIR)}")


def check_xml_patcher() -> None:
    with tempfile.TemporaryDirectory() as d:
        src = os.path.join(d, "fb.xml")
        out1 = os.path.join(d, "fb1.xml")
        out2 = os.path.join(d, "fb2.xml")
        with open(src, "w", encoding="utf-8") as f:
            f.write(SAMPLE_FALLBACK)
        subprocess.check_call(["sh", "-c", f'. "{PATCH_SH}" && patch_android_font_xml "{src}" "{out1}" fallback'])
        subprocess.check_call(["sh", "-c", f'. "{PATCH_SH}" && patch_android_font_xml "{out1}" "{out2}" fallback'])
        with open(out1, encoding="utf-8") as f1, open(out2, encoding="utf-8") as f2:
            t1, t2 = f1.read(), f2.read()
        assert t1 == t2, "XML patching is not idempotent"
        root = ET.fromstring(t1)
        fams = root.findall("family")
        ss = [fam for fam in fams if fam.get("name") == "sans-serif"][0]
        axes_ss = [(a.get("tag"), a.get("stylevalue")) for a in ss.findall(".//axis")]
        assert ("slnt", "-10.0") in axes_ss and all(t != "ital" for t, _ in axes_ss)
        sr = [fam for fam in fams if fam.get("name") == "serif"][0]
        axes_sr = [(a.get("tag"), a.get("stylevalue")) for a in sr.findall(".//axis")]
        assert ("ital", "1.0") in axes_sr
        langs = [fam.get("lang") for fam in fams if fam.get("name") is None]
        assert langs[0] == "und-Cyrl,und-Grek" and langs[1] is None and langs[2] == "und-Arab"

        hsrc = os.path.join(d, "hyp.xml")
        hout = os.path.join(d, "hyp_out.xml")
        with open(hsrc, "w", encoding="utf-8") as f:
            f.write(SAMPLE_HYPEROS)
        subprocess.check_call(["sh", "-c", f'. "{PATCH_SH}" && patch_android_font_xml "{hsrc}" "{hout}" fallback'])
        hroot = ET.fromstring(open(hout, encoding="utf-8").read())
        hfams = hroot.findall("family")
        hss_text = "".join(font.text or "" for font in hfams[0].findall("font"))
        hzh_text = "".join(font.text or "" for font in hfams[-1].findall("font"))
        assert "Roboto-Regular.ttf" in hss_text and "MiSansVF.ttf" not in hss_text
        assert "MiSansVF.ttf" in hzh_text

        csrc = os.path.join(d, "cust.xml")
        cout = os.path.join(d, "cust_out.xml")
        with open(csrc, "w", encoding="utf-8") as f:
            f.write(SAMPLE_CUST)
        subprocess.check_call(["sh", "-c", f'. "{PATCH_SH}" && patch_customization_xml "{csrc}" "{cout}"'])
        croot = ET.fromstring(open(cout, encoding="utf-8").read())
        cfams = {fam.get("name"): fam for fam in croot.findall("family")}
        gs_axes = [(a.get("tag"), a.get("stylevalue")) for a in cfams["google-sans"].findall(".//axis")]
        assert ("slnt", "-10.0") in gs_axes
        clk_fonts = [font.text for font in cfams["google-sans-clock"].findall("font")]
        assert "GoogleSansClock-Italic.ttf" in clk_fonts
        print("[XML-OK] All XML patcher checks passed")


def check_zip(zip_path: str) -> None:
    expected = {
        "module.prop",
        "customize.sh",
        "post-fs-data.sh",
        "post-mount.sh",
        "action.sh",
        "uninstall.sh",
        "common/patch_xml.sh",
        "system/fonts/Font.ttf",
        "system/fonts/DroidSans.ttf",
        "system/fonts/RobotoStatic-Regular.ttf",
        "META-INF/com/google/android/update-binary",
        "META-INF/com/google/android/updater-script",
    }
    with zipfile.ZipFile(zip_path) as z:
        bad = z.testzip()
        assert bad is None, f"Corrupt entry in zip: {bad}"
        names = set(z.namelist())
        missing = expected - names
        assert not missing, f"Missing entries in zip: {missing}"
    print(f"[ZIP-OK] {zip_path} contains all required files and passed CRC check")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--zip", help="Optional built zip path to validate")
    args = parser.parse_args()

    check_shell_scripts()
    check_xml_patcher()
    if args.zip:
        check_zip(args.zip)


if __name__ == "__main__":
    main()
