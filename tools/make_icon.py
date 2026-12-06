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

    # The catalogue's own manifest, one level up. Without it the .xcassets
    # directory is just a folder with a misleading name: `xcodebuild build`
    # copies it and `xcodebuild archive` refuses it. Two lines of JSON, and
    # their absence cost a build.
    (out.parent / "Contents.json").write_text(
        '{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n',
        encoding="utf-8",
    )

    # Only the 1024. Anything else in the folder that the catalogue does not
    # reference is an "unassigned child" warning at best, and this run needs
    # the catalogue to be exactly what it claims to be.
    for stale in out.glob("Icon-*.png"):
        stale.unlink()
    img.save(out / "Icon-1024.png")
    (out / "Contents.json").write_text(contents_json(), encoding="utf-8")

    docs = pathlib.Path("docs")
    docs.mkdir(exist_ok=True)
    img.resize((180, 180), Image.LANCZOS).save(docs / "icon-preview-180.png")
    # 60 pt @2x. This is the test the earlier 34 px blur version failed.
    img.resize((120, 120), Image.LANCZOS).save(docs / "icon-preview-60@2x.png")
    print("wrote Icon-1024.png + Contents.json to", out)





def contents_json():
    import json

    # Single-size 1024, the format Xcode 14 and later want for an iOS app icon.
    #
    # The first version listed all eighteen legacy slots by hand. It built, and
    # then `xcodebuild archive` refused the catalogue — an app icon set written
    # in the old multi-slot shape without the `platform` key is not a valid iOS
    # 17+ icon source. One universal 1024 with `platform: ios` is both simpler
    # and the shape the toolchain actually validates.
    images = [
        {
            "filename": "Icon-1024.png",
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
        }
    ]
    doc = {"images": images, "info": {"author": "xcode", "version": 1}}
    return json.dumps(doc, indent=2) + "\n"


if __name__ == "__main__":
    main()
