#!/usr/bin/env python3
"""Builds Google Play phone screenshots: real app screens on a brand-colored
background with a headline on top.

Usage: python3 scripts/gen_store_screenshots.py <flavor> <lang>

Reads  branding/<flavor>/store_slides.json   (headlines, per-screen top crop)
       branding/<flavor>/screenshots/raw/<lang>/<file>.png   (raw device shots)
       assets/config/<flavor>.json            (primaryColorHex)
Writes branding/<flavor>/screenshots/<lang>/NN_<file>.png  (1080x1920)

The status bar / device bezel is cropped via "crop_top" and optional "crop_x" (pixels per
side, or [left, right]) / "crop_bottom"; a black bottom bar is detected automatically. Needs Pillow.
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

W, H = 1080, 1920
SIDE_CROP = 12
PHONE_W = 880
PHONE_TOP = 400
TITLE_SIZE = 84
TITLE_MAX_W = 920
RADIUS = 56
FONTS = [
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
]


def load_font(size):
    for path in FONTS:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    sys.exit("No bold font with Cyrillic support found")


def hex_rgb(value):
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def crop_screen(img, crop_top, crop_x, crop_bottom=0):
    img = img.convert("RGB")
    width, height = img.size
    bottom = height
    while bottom > height // 2 and sum(img.crop((0, bottom - 1, width, bottom)).resize((1, 1)).getpixel((0, 0))) < 90:
        bottom -= 1
    left, right = crop_x if isinstance(crop_x, list) else (crop_x, crop_x)
    return img.crop((left, crop_top, width - right, bottom - crop_bottom))


def gradient(base):
    top = tuple(int(c * 0.55) for c in base)
    canvas = Image.new("RGB", (W, H))
    draw = ImageDraw.Draw(canvas)
    for y in range(H):
        t = y / (H - 1)
        draw.line([(0, y), (W, y)], fill=tuple(int(top[i] + (base[i] - top[i]) * t) for i in range(3)))
    return canvas


def wrap(draw, text, font):
    lines, line = [], ""
    for word in text.split(' '):  # not split(): it would break on non-breaking spaces too
        trial = f"{line} {word}".strip()
        if draw.textlength(trial, font=font) <= TITLE_MAX_W or not line:
            line = trial
        else:
            lines.append(line)
            line = word
    lines.append(line)
    return lines


def build(screen, title, base):
    canvas = gradient(base)
    draw = ImageDraw.Draw(canvas)
    # Long headlines shrink until they fit in two lines above the phone.
    size = TITLE_SIZE
    while True:
        font = load_font(size)
        lines = wrap(draw, title, font)
        if len(lines) <= 2 or size <= 56:
            break
        size -= 4
    block = len(lines) * int(size * 1.18)
    y = (PHONE_TOP - block) // 2 + 20
    for line in lines:
        x = (W - draw.textlength(line, font=font)) // 2
        draw.text((x, y), line, font=font, fill="white")
        y += int(size * 1.18)

    scale = PHONE_W / screen.width
    shot = screen.resize((PHONE_W, round(screen.height * scale)), Image.LANCZOS)
    visible = Image.new("RGB", (PHONE_W, H - PHONE_TOP), shot.getpixel((14, shot.height // 2)))
    visible.paste(shot.crop((0, 0, PHONE_W, min(shot.height, H - PHONE_TOP))), (0, 0))
    mask = Image.new("L", visible.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, visible.width, visible.height + RADIUS), RADIUS, fill=255)
    left = (W - PHONE_W) // 2

    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (left, PHONE_TOP, left + PHONE_W, H + RADIUS), RADIUS, fill=(0, 0, 0, 90))
    from PIL import ImageFilter
    shadow = shadow.filter(ImageFilter.GaussianBlur(24))
    canvas.paste(shadow, (0, 10), shadow)
    canvas.paste(visible, (left, PHONE_TOP), mask)
    return canvas


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    flavor, lang = sys.argv[1], sys.argv[2]
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    brand = os.path.join(root, "branding", flavor)
    base = hex_rgb(json.load(open(os.path.join(root, "assets", "config", f"{flavor}.json")))["primaryColorHex"])
    slides = json.load(open(os.path.join(brand, "store_slides.json")))[lang]
    out_dir = os.path.join(brand, "screenshots", lang)
    os.makedirs(out_dir, exist_ok=True)
    for index, slide in enumerate(slides, 1):
        raw = Image.open(os.path.join(brand, "screenshots", "raw", lang, slide["file"] + ".png"))
        result = build(crop_screen(raw, slide["crop_top"], slide.get("crop_x", SIDE_CROP), slide.get("crop_bottom", 0)), slide["title"], base)
        path = os.path.join(out_dir, f"{index:02d}_{slide['file']}.png")
        result.save(path)
        print(path)


if __name__ == "__main__":
    main()
