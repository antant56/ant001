#!/usr/bin/env python3
"""Generate Xiaomi Redmi Note 10 Pro (Onyx Gray) Android Emulator skin assets."""

from pathlib import Path
from PIL import Image, ImageDraw

CANVAS_W = 1220
CANVAS_H = 2580

BODY_X0 = 14
BODY_Y0 = 0
BODY_X1 = 1206
BODY_Y1 = 2580
BODY_W = BODY_X1 - BODY_X0  # 1192
BODY_H = BODY_Y1 - BODY_Y0  # 2580

SCREEN_X = 70
SCREEN_Y = 82
SCREEN_W = 1080
SCREEN_H = 2400

OUTER_RADIUS = 92

BUTTONS = {
    "volume_up": {"key": "volume-up", "file": "button_vol_up.png", "x": 1206, "y": 560, "w": 14, "h": 160},
    "volume_down": {"key": "volume-down", "file": "button_vol_down.png", "x": 1206, "y": 735, "w": 14, "h": 160},
    "power": {"key": "power", "file": "button_power.png", "x": 1206, "y": 970, "w": 14, "h": 195},
}


def build_background() -> Image.Image:
    img = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Side buttons rendered slightly behind the frame edge (Onyx Gray anodized metal)
    for name, spec in BUTTONS.items():
        bx0 = spec["x"] - 4
        by0 = spec["y"]
        bx1 = spec["x"] + spec["w"] - 1
        by1 = spec["y"] + spec["h"] - 1
        if name == "power":
            # Redmi Note 10 Pro has a flatter, slightly wider/recessed side fingerprint power key
            fill_col = (78, 84, 94, 255)
            rim_col = (128, 136, 148, 255)
            draw.rounded_rectangle([bx0, by0, bx1 - 2, by1], radius=5, fill=fill_col, outline=rim_col, width=1)
            # Subtle silver accent stripe along fingerprint surface
            draw.line([(bx1 - 4, by0 + 14), (bx1 - 4, by1 - 14)], fill=(150, 158, 170, 210), width=2)
        else:
            fill_col = (70, 75, 84, 255)
            rim_col = (118, 125, 138, 255)
            draw.rounded_rectangle([bx0, by0, bx1, by1], radius=6, fill=fill_col, outline=rim_col, width=1)

    # Outer metallic Onyx Gray chassis
    draw.rounded_rectangle(
        [BODY_X0, BODY_Y0, BODY_X1 - 1, BODY_Y1 - 1],
        radius=OUTER_RADIUS,
        fill=(56, 60, 68, 255),
    )

    # Subtle metallic outer rim highlight & shadow chamfer
    draw.rounded_rectangle(
        [BODY_X0 + 2, BODY_Y0 + 2, BODY_X1 - 3, BODY_Y1 - 3],
        radius=OUTER_RADIUS - 2,
        fill=(38, 41, 47, 255),
        outline=(112, 118, 130, 230),
        width=2,
    )

    # Inner brushed Onyx Gray bezel step
    draw.rounded_rectangle(
        [BODY_X0 + 8, BODY_Y0 + 8, BODY_X1 - 9, BODY_Y1 - 9],
        radius=OUTER_RADIUS - 6,
        fill=(18, 19, 22, 255),
        outline=(74, 79, 89, 220),
        width=2,
    )

    # Glossy jet-black front glass face
    draw.rounded_rectangle(
        [BODY_X0 + 13, BODY_Y0 + 13, BODY_X1 - 14, BODY_Y1 - 14],
        radius=OUTER_RADIUS - 10,
        fill=(10, 11, 13, 255),
    )

    # Subtle 1px outer frame around the 1080x2400 AMOLED display opening
    draw.rectangle(
        [SCREEN_X - 2, SCREEN_Y - 2, SCREEN_X + SCREEN_W + 1, SCREEN_Y + SCREEN_H + 1],
        outline=(34, 37, 42, 255),
        width=2,
    )

    # Top bezel earpiece speaker grille (centered above display)
    center_x = SCREEN_X + SCREEN_W // 2
    speaker_w = 210
    speaker_h = 8
    speaker_x0 = center_x - speaker_w // 2
    speaker_y0 = 32
    draw.rounded_rectangle(
        [speaker_x0, speaker_y0, speaker_x0 + speaker_w, speaker_y0 + speaker_h],
        radius=4,
        fill=(32, 35, 40, 255),
        outline=(52, 56, 64, 255),
        width=1,
    )
    # Fine mesh dots inside earpiece slit
    for dx in range(speaker_x0 + 8, speaker_x0 + speaker_w - 6, 8):
        draw.ellipse([dx, speaker_y0 + 2, dx + 3, speaker_y0 + 5], fill=(18, 20, 24, 255))

    # Subtle ambient light / proximity sensor window next to earpiece
    draw.ellipse([center_x + 132, 31, center_x + 144, 43], fill=(18, 22, 28, 255), outline=(36, 40, 48, 255))

    # Exact 1080x2400 transparent cutout for the emulated Android display
    transparent_cutout = Image.new("RGBA", (SCREEN_W, SCREEN_H), (0, 0, 0, 0))
    img.paste(transparent_cutout, (SCREEN_X, SCREEN_Y))

    return img


def build_button_highlight(width: int, height: int, is_power: bool = False) -> Image.Image:
    img = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    glow = (120, 200, 255, 130) if is_power else (255, 255, 255, 125)
    draw.rounded_rectangle([0, 0, width - 1, height - 1], radius=5, fill=glow)
    return img


def build_layout() -> str:
    vol_up = BUTTONS["volume_up"]
    vol_down = BUTTONS["volume_down"]
    power = BUTTONS["power"]
    return (
        "parts {\n"
        "    device {\n"
        "        display {\n"
        f"            width {SCREEN_W}\n"
        f"            height {SCREEN_H}\n"
        "            x 0\n"
        "            y 0\n"
        "        }\n"
        "    }\n"
        "    portrait {\n"
        "        background {\n"
        "            image background_port.png\n"
        "        }\n"
        "        buttons {\n"
        "            volume-up {\n"
        f"                image {vol_up['file']}\n"
        f"                x {vol_up['x']}\n"
        f"                y {vol_up['y']}\n"
        "            }\n"
        "            volume-down {\n"
        f"                image {vol_down['file']}\n"
        f"                x {vol_down['x']}\n"
        f"                y {vol_down['y']}\n"
        "            }\n"
        "            power {\n"
        f"                image {power['file']}\n"
        f"                x {power['x']}\n"
        f"                y {power['y']}\n"
        "            }\n"
        "        }\n"
        "    }\n"
        "}\n"
        "\n"
        "layouts {\n"
        "    portrait {\n"
        f"        width {CANVAS_W}\n"
        f"        height {CANVAS_H}\n"
        "        color 0x00000000\n"
        "        part1 {\n"
        "            name portrait\n"
        "            x 0\n"
        "            y 0\n"
        "        }\n"
        "        part2 {\n"
        "            name device\n"
        f"            x {SCREEN_X}\n"
        f"            y {SCREEN_Y}\n"
        "        }\n"
        "    }\n"
        "}\n"
    )


def build_hardware_ini() -> str:
    return (
        f"hw.lcd.width={SCREEN_W}\n"
        f"hw.lcd.height={SCREEN_H}\n"
        "hw.lcd.density=440\n"
        "hw.mainKeys=no\n"
        "hw.keyboard=yes\n"
        "hw.dPad=no\n"
        "hw.trackBall=no\n"
        "hw.audioInput=yes\n"
        "hw.audioOutput=yes\n"
        "hw.battery=yes\n"
        "hw.gps=yes\n"
        "hw.accelerometer=yes\n"
        "hw.sensors.orientation=yes\n"
        "hw.sensors.proximity=yes\n"
        "hw.camera.back=virtualscene\n"
        "hw.camera.front=emulated\n"
    )


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    skin_dir = repo_root / "skins" / "redmi_note_10_pro"
    skin_dir.mkdir(parents=True, exist_ok=True)

    bg = build_background()
    bg.save(skin_dir / "background_port.png", format="PNG")

    for name, spec in BUTTONS.items():
        btn = build_button_highlight(spec["w"], spec["h"], is_power=(name == "power"))
        btn.save(skin_dir / spec["file"], format="PNG")

    (skin_dir / "layout").write_bytes(build_layout().encode("utf-8"))
    (skin_dir / "hardware.ini").write_bytes(build_hardware_ini().encode("utf-8"))
    print(f"Generated Redmi Note 10 Pro skin in: {skin_dir}")


if __name__ == "__main__":
    main()
