#!/usr/bin/env python3
"""Automated validation suite for the Redmi Note 10 Pro Windows AVD kit."""

import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from PIL import Image


def check_balanced_delimiters(text: str, rel_path: str, errors: list[str]) -> None:
    """Check rough brace/paren balance outside PowerShell strings and comments."""
    braces = 0
    parens = 0
    in_single = False
    in_double = False
    in_here_single = False
    in_here_double = False
    lines = text.splitlines()

    for line_no, line in enumerate(lines, start=1):
        stripped = line.lstrip()
        if not in_single and not in_double and not in_here_single and not in_here_double:
            if stripped.startswith("#"):
                continue

        if in_here_single:
            if line.startswith("'@"):
                in_here_single = False
            continue
        if in_here_double:
            if line.startswith('"@'):
                in_here_double = False
            continue

        if not in_single and not in_double:
            if line.rstrip().endswith("@'"):
                in_here_single = True
                continue
            if line.rstrip().endswith('@"'):
                in_here_double = True
                continue

        i = 0
        while i < len(line):
            ch = line[i]
            nxt = line[i + 1] if i + 1 < len(line) else ""

            if in_single:
                if ch == "'" and nxt == "'":
                    i += 2
                    continue
                if ch == "'":
                    in_single = False
                i += 1
                continue

            if in_double:
                if ch == "`" and i + 1 < len(line):
                    i += 2
                    continue
                if ch == '"' and nxt == '"':
                    i += 2
                    continue
                if ch == '"':
                    in_double = False
                i += 1
                continue

            if ch == "#":
                break
            if ch == "'":
                in_single = True
            elif ch == '"':
                in_double = True
            elif ch == "{":
                braces += 1
            elif ch == "}":
                braces -= 1
                if braces < 0:
                    errors.append(f"{rel_path}:{line_no}: unexpected closing '}}'")
                    braces = 0
            elif ch == "(":
                parens += 1
            elif ch == ")":
                parens -= 1
                if parens < 0:
                    errors.append(f"{rel_path}:{line_no}: unexpected closing ')'")
                    parens = 0
            i += 1

    if braces != 0:
        errors.append(f"{rel_path}: unbalanced '{{' / '}}' (delta={braces})")
    if parens != 0:
        errors.append(f"{rel_path}: unbalanced '(' / ')' (delta={parens})")


def main() -> int:
    repo = Path(__file__).resolve().parent.parent
    errors: list[str] = []

    required_files = [
        "config/settings.json",
        "profiles/redmi_note_10_pro_specs.json",
        "profiles/redmi_note_10_pro_devices.xml",
        "tools/generate_skin.py",
        "skins/redmi_note_10_pro/background_port.png",
        "skins/redmi_note_10_pro/button_vol_up.png",
        "skins/redmi_note_10_pro/button_vol_down.png",
        "skins/redmi_note_10_pro/button_power.png",
        "skins/redmi_note_10_pro/layout",
        "skins/redmi_note_10_pro/hardware.ini",
        "scripts/common.ps1",
        "scripts/check-env.ps1",
        "scripts/enable-hypervisor.ps1",
        "scripts/configure-avd.ps1",
        "scripts/setup.ps1",
        "scripts/start-emulator.ps1",
        "scripts/install-apk.ps1",
        "scripts/toolbox.ps1",
        "0-Check-System.bat",
        "1-Install-Setup.bat",
        "2-Start-RedmiNote10Pro.bat",
        "3-Install-APK.bat",
        "4-Toolbox.bat",
        "apks/README.txt",
        "README.md",
    ]
    for rel in required_files:
        if not (repo / rel).exists():
            errors.append(f"Missing required file: {rel}")

    # 1. JSON validation (no BOM + valid schema)
    for json_rel in ["config/settings.json", "profiles/redmi_note_10_pro_specs.json"]:
        p = repo / json_rel
        raw_bytes = p.read_bytes()
        if raw_bytes.startswith(b"\xef\xbb\xbf"):
            errors.append(f"{json_rel}: must NOT have UTF-8 BOM")
        try:
            data = json.loads(raw_bytes.decode("utf-8"))
        except Exception as exc:
            errors.append(f"{json_rel}: invalid JSON: {exc}")
            continue
        if json_rel == "config/settings.json":
            expected_keys = {
                "AvdName": "Redmi_Note_10_Pro",
                "ScreenWidth": 1080,
                "ScreenHeight": 2400,
                "ScreenDensity": 440,
                "ApiLevel": 33,
                "ImageVariant": "google_apis_playstore",
                "Abi": "x86_64",
            }
            for k, v in expected_keys.items():
                if data.get(k) != v:
                    errors.append(f"config/settings.json: expected {k}={v!r}, got {data.get(k)!r}")

    # 2. XML validation (no BOM + expected Redmi Note 10 Pro values)
    xml_path = repo / "profiles/redmi_note_10_pro_devices.xml"
    xml_bytes = xml_path.read_bytes()
    if xml_bytes.startswith(b"\xef\xbb\xbf"):
        errors.append("profiles/redmi_note_10_pro_devices.xml: must NOT have UTF-8 BOM")
    try:
        tree = ET.fromstring(xml_bytes.decode("utf-8"))
        ns = {"d": "http://schemas.android.com/sdk/devices/3"}
        dev_name = tree.findtext("d:device/d:name", namespaces=ns)
        mfg = tree.findtext("d:device/d:manufacturer", namespaces=ns)
        xdim = tree.findtext("d:device/d:hardware/d:screen/d:dimensions/d:x-dimension", namespaces=ns)
        ydim = tree.findtext("d:device/d:hardware/d:screen/d:dimensions/d:y-dimension", namespaces=ns)
        skin_tag = tree.findtext("d:device/d:hardware/d:skin", namespaces=ns)
        if dev_name != "Redmi Note 10 Pro" or mfg != "Xiaomi":
            errors.append(f"devices.xml unexpected name/mfg: {dev_name!r} / {mfg!r}")
        if xdim != "1080" or ydim != "2400":
            errors.append(f"devices.xml unexpected dimensions: {xdim}x{ydim}")
        if skin_tag != "redmi_note_10_pro":
            errors.append(f"devices.xml unexpected skin: {skin_tag!r}")
    except Exception as exc:
        errors.append(f"profiles/redmi_note_10_pro_devices.xml: invalid XML: {exc}")

    # 3. Skin validation
    skin_dir = repo / "skins/redmi_note_10_pro"
    bg_path = skin_dir / "background_port.png"
    with Image.open(bg_path) as bg:
        if bg.mode != "RGBA" or bg.size != (1220, 2580):
            errors.append(f"background_port.png: expected RGBA 1220x2580, got {bg.mode} {bg.size}")
        cutout = bg.crop((70, 82, 70 + 1080, 82 + 2400))
        alpha_extrema = cutout.getchannel("A").getextrema()
        if alpha_extrema != (0, 0):
            errors.append(f"background_port.png: display cutout alpha must be (0, 0), got {alpha_extrema}")

    button_expected = {
        "button_vol_up.png": (14, 160),
        "button_vol_down.png": (14, 160),
        "button_power.png": (14, 195),
    }
    for fname, dims in button_expected.items():
        with Image.open(skin_dir / fname) as bimg:
            if bimg.mode != "RGBA" or bimg.size != dims:
                errors.append(f"{fname}: expected RGBA {dims}, got {bimg.mode} {bimg.size}")

    layout_bytes = (skin_dir / "layout").read_bytes()
    if layout_bytes.startswith(b"\xef\xbb\xbf"):
        errors.append("skins/redmi_note_10_pro/layout: must NOT have UTF-8 BOM")
    layout_text = layout_bytes.decode("utf-8")
    for token in ["parts {", "layouts {", "width 1080", "height 2400", "width 1220", "height 2580", "volume-up {", "volume-down {", "power {"]:
        if token not in layout_text:
            errors.append(f"layout missing expected block/token: {token}")
    for img_ref in re.findall(r"image\s+(\S+\.png)", layout_text):
        if not (skin_dir / img_ref).exists():
            errors.append(f"layout references missing image: {img_ref}")

    hw_bytes = (skin_dir / "hardware.ini").read_bytes()
    if hw_bytes.startswith(b"\xef\xbb\xbf"):
        errors.append("skins/redmi_note_10_pro/hardware.ini: must NOT have UTF-8 BOM")
    hw_text = hw_bytes.decode("utf-8")
    for line in ["hw.lcd.width=1080", "hw.lcd.height=2400", "hw.lcd.density=440"]:
        if line not in hw_text:
            errors.append(f"hardware.ini missing {line}")

    # 4. PowerShell 5.1 lints, BOM, CRLF, and delimiter checks
    ps1_files = sorted((repo / "scripts").glob("*.ps1"))
    if len(ps1_files) < 8:
        errors.append(f"Expected 8 .ps1 files in scripts/, found {len(ps1_files)}")

    for ps1 in ps1_files:
        rel = ps1.relative_to(repo).as_posix()
        raw = ps1.read_bytes()
        if not raw.startswith(b"\xef\xbb\xbf"):
            errors.append(f"{rel}: missing required UTF-8 BOM for PowerShell 5.1")
        if b"\r\n" not in raw or b"\n" in raw.replace(b"\r\n", b""):
            errors.append(f"{rel}: must use CRLF line endings exclusively")

        text = raw.decode("utf-8-sig")
        if "-AsHashtable" in text:
            errors.append(f"{rel}: uses PS7-only -AsHashtable")
        if re.search(r"Set-Content\b[^\r\n]*-Encoding[ \t]+UTF8", text, re.IGNORECASE):
            errors.append(f"{rel}: uses Set-Content -Encoding UTF8 (writes BOM in PS 5.1)")
        if "-AdditionalChildPath" in text or re.search(r"Join-Path[ \t]+[^\r\n()'\"]+[ \t]+['\"][^'\"]+['\"][ \t]+['\"]", text):
            errors.append(f"{rel}: possible 3-arg Join-Path (PS7-only)")
        if re.search(r"[ \t]\?\?[ \t]", text):
            errors.append(f"{rel}: uses PS7-only null-coalescing '??' operator")
        if re.search(r"sdkmanager(?:\.bat)?[\"']?\s+[\"']tools[\"']", text):
            errors.append(f"{rel}: references deprecated sdkmanager 'tools' package")
        if "Expand-Archive" in text:
            errors.append(f"{rel}: uses Expand-Archive (unsafe for .xapk/.apks in PS 5.1)")

        check_balanced_delimiters(text, rel, errors)

        # Verify referenced sibling scripts exist
        for ref in re.findall(r"([A-Za-z0-9_-]+\.ps1)", text):
            if ref != ps1.name and not (repo / "scripts" / ref).exists():
                errors.append(f"{rel}: references missing script scripts/{ref}")

    # 5. Batch file checks (pure ASCII, CRLF, valid .ps1 targets)
    bat_files = sorted(repo.glob("*.bat"))
    if len(bat_files) < 5:
        errors.append(f"Expected 5 .bat launchers in repo root, found {len(bat_files)}")

    for bat in bat_files:
        rel = bat.relative_to(repo).as_posix()
        raw = bat.read_bytes()
        try:
            text = raw.decode("ascii")
        except UnicodeDecodeError:
            errors.append(f"{rel}: .bat file must be pure ASCII")
            continue
        if b"\r\n" not in raw or b"\n" in raw.replace(b"\r\n", b""):
            errors.append(f"{rel}: .bat file must use CRLF line endings exclusively")
        if "chcp 65001" not in text:
            errors.append(f"{rel}: missing 'chcp 65001'")
        for target_ps1 in re.findall(r"scripts\\([A-Za-z0-9_-]+\.ps1)", text):
            if not (repo / "scripts" / target_ps1).exists():
                errors.append(f"{rel}: targets missing script scripts/{target_ps1}")

    if errors:
        print("VALIDATION FAILED:")
        for err in errors:
            print(f"  - {err}")
        return 1

    print(
        f"ALL CHECKS PASSED: {len(ps1_files)} .ps1 scripts (UTF-8 BOM + CRLF + PS5.1 lints), "
        f"{len(bat_files)} .bat launchers (ASCII + CRLF), JSON/XML profiles, and skin assets verified."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
