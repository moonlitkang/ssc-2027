"""Generates the app icon.

Run: python tools/make_icon.py
Writes ThirdRow.swiftpm/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
and two previews in docs/ (180 px and 60 px, the size the icon is judged at).

The icon is the thesis of the piece at 60 pt: a board, and an x you have to
work at. No room, no desk, no heads — at icon size those are noise, and every
school app already has a pencil in it.

An earlier version blurred the glyph by 34 px, which is what a defocused eye
would actually do to it, and at 60 pt it became an unreadable smudge. That is
the honest rendering and the wrong icon: an icon has to survive being 60 px
wide before it is allowed to be a picture of anything. The compromise is a
calligraphic x — thick and thin strokes, the way a hand writes a variable —
softened by 14 px, and dusted. It reads as chalk on a board rather than as a
typeface, which is the part that carries.

Colours are AppTheme.board and AppTheme.chalk. The numbers are duplicated here
because a Python script cannot import Swift and the guard does not read PNGs.
"""

import pathlib
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

W = 1024
SS = 3  # supersample, so the glyph edge is clean before it is softened

BOARD = (33, 48, 43)  # AppTheme.board  (0.13, 0.19, 0.17)
CHALK = (237, 237, 230)  # AppTheme.chalk (0.93, 0.93, 0.90)

GLYPH_SCALE = 0.86
BLUR = 14  # px at 1024 — ~0.8 pt at 60 pt: soft, still legible
DUST = 2  # ± per channel; chalk dust, not noise art

# Bold italic serif: variable names on a board are written slanted and the
# downstrokes are heavy. A geometric sans reads as a keyboard, which this is not.
FONT_CANDIDATES = [
    r"C:\Windows\Fonts\timesbi.ttf",
    r"C:\Windows\Fonts\georgiab.ttf",
    r"C:\Windows\Fonts\timesi.ttf",
    "/System/Library/Fonts/Supplemental/Times New Roman Bold Italic.ttf",
]


def load_font(size):
    for path in FONT_CANDIDATES:
        if pathlib.Path(path).exists():
            return ImageFont.truetype(path, size)
    for name in ("DejaVuSerif-BoldItalic.ttf", "DejaVuSerif-Bold.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    raise SystemExit("no bold serif font found; add one to FONT_CANDIDATES")


def main():
    big = W * SS
    img = Image.new("RGB", (big, big), BOARD)
    draw = ImageDraw.Draw(img)

    font = load_font(int(big * GLYPH_SCALE))
    bbox = draw.textbbox((0, 0), "x", font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    # Optical centring on the ink box. The typographic box carries descender
    # space the glyph does not use, and centring on it sits the x too high.
    draw.text(((big - tw) / 2 - bbox[0], (big - th) / 2 - bbox[1]),
              "x", font=font, fill=CHALK)

    img = img.resize((W, W), Image.LANCZOS)
    # One pass, no sharpening afterwards. A sharpened blur reads as a filter,
    # and the whole piece is an argument against that.
    img = img.filter(ImageFilter.GaussianBlur(BLUR))

    # Chalk is not a flat fill, and a board this dark shows the dust. The seed
    # is the submission opening day so the file is reproducible.
    rnd = random.Random(20270208)
    px = img.load()
    for y in range(W):
        for x in range(W):
            r, g, b = px[x, y]
            d = rnd.randint(-DUST, DUST)
            px[x, y] = (
                max(0, min(255, r + d)),
                max(0, min(255, g + d)),
                max(0, min(255, b + d)),
            )

    out = pathlib.Path("ThirdRow.swiftpm/Assets.xcassets/AppIcon.appiconset")
    out.mkdir(parents=True, exist_ok=True)

    # The full iOS set rather than the single 1024 that Xcode 14 accepts.
    # Single-size icons need the compiler to agree with you about which one it
    # is; a full set is understood by every toolchain, and this project is
    # built by Codemagic, which is not Xcode's GUI. Cheap insurance.
    for name, px in SIZES:
        img.resize((px, px), Image.LANCZOS).save(out / name)
    (out / "Contents.json").write_text(contents_json(), encoding="utf-8")

    docs = pathlib.Path("docs")
    docs.mkdir(exist_ok=True)
    img.resize((180, 180), Image.LANCZOS).save(docs / "icon-preview-180.png")
    # 60 pt @2x. This is the test the earlier 34 px blur version failed.
    img.resize((120, 120), Image.LANCZOS).save(docs / "icon-preview-60@2x.png")
    print("wrote %d icons + Contents.json to %s" % (len(SIZES), out))


# (filename, pixels) — every slot an iOS app icon set can hold.
SIZES = [
    ("Icon-20@2x.png", 40), ("Icon-20@3x.png", 60),
    ("Icon-29@2x.png", 58), ("Icon-29@3x.png", 87),
    ("Icon-40@2x.png", 80), ("Icon-40@3x.png", 120),
    ("Icon-60@2x.png", 120), ("Icon-60@3x.png", 180),
    ("Icon-20.png", 20), ("Icon-29.png", 29), ("Icon-40.png", 40),
    ("Icon-76.png", 76), ("Icon-76@2x.png", 152), ("Icon-83.5@2x.png", 167),
    ("Icon-1024.png", 1024),
]

# (idiom, size string, scale, filename)
SLOTS = [
    ("iphone", "20x20", "2x", "Icon-20@2x.png"),
    ("iphone", "20x20", "3x", "Icon-20@3x.png"),
    ("iphone", "29x29", "2x", "Icon-29@2x.png"),
    ("iphone", "29x29", "3x", "Icon-29@3x.png"),
    ("iphone", "40x40", "2x", "Icon-40@2x.png"),
    ("iphone", "40x40", "3x", "Icon-40@3x.png"),
    ("iphone", "60x60", "2x", "Icon-60@2x.png"),
    ("iphone", "60x60", "3x", "Icon-60@3x.png"),
    ("ipad", "20x20", "1x", "Icon-20.png"),
    ("ipad", "20x20", "2x", "Icon-20@2x.png"),
    ("ipad", "29x29", "1x", "Icon-29.png"),
    ("ipad", "29x29", "2x", "Icon-29@2x.png"),
    ("ipad", "40x40", "1x", "Icon-40.png"),
    ("ipad", "40x40", "2x", "Icon-40@2x.png"),
    ("ipad", "76x76", "1x", "Icon-76.png"),
    ("ipad", "76x76", "2x", "Icon-76@2x.png"),
    ("ipad", "83.5x83.5", "2x", "Icon-83.5@2x.png"),
    ("ios-marketing", "1024x1024", "1x", "Icon-1024.png"),
]


def contents_json():
    import json

    images = [
        {"filename": f, "idiom": idiom, "scale": scale, "size": size}
        for idiom, size, scale, f in SLOTS
    ]
    doc = {"images": images, "info": {"author": "xcode", "version": 1}}
    return json.dumps(doc, indent=2) + "\n"


if __name__ == "__main__":
    main()
