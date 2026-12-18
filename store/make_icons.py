#!/usr/bin/env python3
"""Render every launcher and store icon from one 1024 canvas.

    python3 store/make_icons.py

Writes the Android mipmaps, the adaptive foreground and background, the Play
512 icon and the iOS AppIcon set. Nothing here is hand-edited art: the mark
lives in store/icon_mark.py and this file only sizes and grounds it.
"""
from __future__ import annotations

import json
import os

from PIL import Image, ImageDraw

from icon_mark import PALETTE, draw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def tile(size: int, mark_share: float = 0.62) -> Image.Image:
    """The sea tile with the mark centred at `mark_share` of the canvas."""
    grad = Image.new("RGB", (1, size))
    for y in range(size):
        t = y / max(1, size - 1)
        grad.putpixel((0, y), tuple(
            round(PALETTE["top"][i] + (PALETTE["bottom"][i] - PALETTE["top"][i]) * t)
            for i in range(3)
        ))
    img = grad.resize((size, size)).convert("RGBA")
    d = ImageDraw.Draw(img)
    g = int(size * mark_share)
    mark = Image.new("RGBA", (g, g), (0, 0, 0, 0))
    draw(ImageDraw.Draw(mark), g, PALETTE["accent"])
    img.alpha_composite(mark, ((size - g) // 2, (size - g) // 2))
    return img


def write(img: Image.Image, path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.convert("RGB").save(path, "PNG", optimize=True)
    print(f"{path}  {img.width}x{img.height}")


def main() -> None:
    res = os.path.join(ROOT, "android", "app", "src", "main", "res")

    # Classic launcher icons.
    for folder, px in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                       ("xxhdpi", 144), ("xxxhdpi", 192)]:
        write(tile(px), os.path.join(res, f"mipmap-{folder}", "ic_launcher.png"))

    # Adaptive icon: the foreground is the mark alone, inset to the safe zone.
    for folder, px in [("mdpi", 108), ("hdpi", 162), ("xhdpi", 216),
                       ("xxhdpi", 324), ("xxxhdpi", 432)]:
        fg = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        g = int(px * 0.44)
        mark = Image.new("RGBA", (g, g), (0, 0, 0, 0))
        draw(ImageDraw.Draw(mark), g, PALETTE["accent"])
        fg.alpha_composite(mark, ((px - g) // 2, (px - g) // 2))
        path = os.path.join(res, f"drawable-{folder}", "ic_launcher_foreground.png")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        fg.save(path, "PNG", optimize=True)
        print(f"{path}  {px}x{px}")

    xml = os.path.join(res, "mipmap-anydpi-v26")
    os.makedirs(xml, exist_ok=True)
    for name in ("ic_launcher.xml", "ic_launcher_round.xml"):
        with open(os.path.join(xml, name), "w", encoding="utf-8") as fh:
            fh.write('<?xml version="1.0" encoding="utf-8"?>\n'
                     '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
                     '    <background android:drawable="@color/ic_launcher_background"/>\n'
                     '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
                     '</adaptive-icon>\n')
    values = os.path.join(res, "values")
    os.makedirs(values, exist_ok=True)
    with open(os.path.join(values, "ic_launcher_background.xml"), "w", encoding="utf-8") as fh:
        fh.write('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
                 '    <color name="ic_launcher_background">#12564C</color>\n</resources>\n')

    # Play listing icon.
    write(tile(512, mark_share=0.70), os.path.join(ROOT, "store", "icon", "play-512.png"))

    # iOS: every size the asset catalogue asks for.
    iconset = os.path.join(ROOT, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset")
    contents = os.path.join(iconset, "Contents.json")
    if os.path.exists(contents):
        with open(contents, encoding="utf-8") as fh:
            data = json.load(fh)
        for entry in data.get("images", []):
            name = entry.get("filename")
            scale = int(entry.get("scale", "1x").rstrip("x"))
            pts = float(entry.get("size", "1024x1024").split("x")[0])
            px = int(round(pts * scale))
            if not name:
                continue
            img = tile(px)
            img.convert("RGB").save(os.path.join(iconset, name), "PNG", optimize=True)
            print(f"{os.path.join(iconset, name)}  {px}x{px}")


if __name__ == "__main__":
    main()
