#!/usr/bin/env python3
"""Draws the source images for the app icons and launch screens.

    python3 tool/brand/generate_brand_assets.py
    dart run flutter_launcher_icons
    dart run flutter_native_splash:create

The mark is the same one BrandMark paints in lib/core/widgets/brand.dart: a
low sun resting on the horizon, its reflection breaking into two lines on the
water, white on the amber-to-terracotta "sunset" gradient. Everything is drawn
at 4x and scaled down, so edges stay smooth. Needs only Pillow.
"""

from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "brand"
SERIF = ROOT / "assets" / "fonts" / "InstrumentSerif-Regular.ttf"

AMBER = (0xF4, 0xA2, 0x59)
TERRACOTTA = (0xE2, 0x72, 0x5B)
INK = (0x14, 0x16, 0x1C)
BONE = (0xF5, 0xF1, 0xEA)

SS = 4  # supersampling factor

# Mark geometry, in units of the tile's side (BrandMark with sunrise = 1).
SUN = (0.5, 0.55, 0.2)  # centre x, centre y, radius
SUN_CLIP = 0.565  # the sun is hidden below this line
STROKE = 0.07
LINES = ((0.60, 0.22, 0.78, 1.0), (0.73, 0.34, 0.66, 0.85), (0.845, 0.43, 0.57, 0.7))


def glyph_mask(canvas, x0, y0, side, fade=True):
    """Alpha of the glyph for a tile of `side` px at (x0, y0) on a square canvas."""
    w = canvas * SS
    k = side * SS
    ox, oy = x0 * SS, y0 * SS

    sun = Image.new("L", (w, w), 0)
    d = ImageDraw.Draw(sun)
    cx, cy, r = ox + SUN[0] * k, oy + SUN[1] * k, SUN[2] * k
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    d.rectangle((0, oy + SUN_CLIP * k, w, w), fill=0)

    lines = Image.new("L", (w, w), 0)
    d = ImageDraw.Draw(lines)
    half = STROKE * k / 2
    for y, x1, x2, alpha in LINES:
        value = round(255 * (alpha if fade else 1))
        ya, xa, xb = oy + y * k, ox + x1 * k, ox + x2 * k
        d.rectangle((xa, ya - half, xb, ya + half), fill=value)
        d.ellipse((xa - half, ya - half, xa + half, ya + half), fill=value)
        d.ellipse((xb - half, ya - half, xb + half, ya + half), fill=value)

    return ImageChops.lighter(sun, lines).resize((canvas, canvas), Image.LANCZOS)


def diagonal(canvas, x0, y0, side):
    """Top-left to bottom-right gradient stop (0-255), clamped outside the tile."""
    lut = bytes(max(0, min(255, round(255 * (i - x0 - y0) / (2 * side)))) for i in range(2 * canvas))
    rows = b"".join(lut[y : y + canvas] for y in range(canvas))
    return Image.frombytes("L", (canvas, canvas), rows)


def sunset(canvas, x0=0, y0=0, side=None):
    side = side or canvas
    amber = Image.new("RGB", (canvas, canvas), AMBER)
    terracotta = Image.new("RGB", (canvas, canvas), TERRACOTTA)
    return Image.composite(terracotta, amber, diagonal(canvas, x0, y0, side))


def tile_mask(canvas, x0, y0, side):
    """Rounded square, corner radius 0.28 of the side, like BrandMark."""
    big = Image.new("L", (canvas * SS, canvas * SS), 0)
    box = (x0 * SS, y0 * SS, (x0 + side) * SS - 1, (y0 + side) * SS - 1)
    ImageDraw.Draw(big).rounded_rectangle(box, radius=0.28 * side * SS, fill=255)
    return big.resize((canvas, canvas), Image.LANCZOS)


def white_on(base, mask):
    out = base.convert("RGBA")
    out.alpha_composite(Image.merge("RGBA", (*Image.new("RGB", base.size, (255, 255, 255)).split(), mask)))
    return out


def tile(canvas, side):
    """The mark as BrandMark draws it, centred on a transparent canvas."""
    x0 = (canvas - side) / 2
    art = white_on(sunset(canvas, x0, x0, side), glyph_mask(canvas, x0, x0, side))
    art.putalpha(ImageChops.multiply(art.getchannel("A"), tile_mask(canvas, x0, x0, side)))
    return art


def wordmark(color, size=(800, 320), font_px=120):
    """"Elsewhere" in Instrument Serif, for the bottom of the launch screen."""
    img = Image.new("RGBA", (size[0] * SS, size[1] * SS), (0, 0, 0, 0))
    font = ImageFont.truetype(str(SERIF), font_px * SS)
    d = ImageDraw.Draw(img)
    d.text((img.width / 2, img.height / 2), "Elsewhere", font=font, fill=(*color, 255), anchor="mm")
    return img.resize(size, Image.LANCZOS)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    n = 1024

    # iOS, web and legacy Android: the full tile; the platforms round it.
    white_on(sunset(n), glyph_mask(n, 0, 0, n)).convert("RGB").save(OUT / "app_icon.png")

    # Android adaptive icon. The launcher shows roughly the middle two thirds,
    # so the gradient runs corner to corner across that part.
    third = n / 6
    sunset(n, third, third, n * 2 / 3).save(OUT / "app_icon_background.png")
    fg = Image.new("RGBA", (n, n), (255, 255, 255, 0))
    fg.putalpha(glyph_mask(n, 0, 0, n))
    fg.save(OUT / "app_icon_foreground.png")

    # iOS 18 dark: the glyph in sunset colours; the system draws the backdrop.
    dark = sunset(n).convert("RGBA")
    dark.putalpha(glyph_mask(n, 0, 0, n, fade=False))
    dark.save(OUT / "app_icon_ios_dark.png")

    # iOS 18 tinted: grey levels only; the system supplies the colour.
    black = Image.new("RGB", (n, n), (0, 0, 0))
    white_on(black, glyph_mask(n, 0, 0, n)).convert("L").convert("RGB").save(OUT / "app_icon_ios_tinted.png")

    # Launch screens. `image` is read as 4x, so 384 px shows at 96 pt.
    tile(384, 384).save(OUT / "splash_logo.png")
    # Android 12+ crops the launch icon to a 768 px circle in the middle.
    tile(1152, 560).save(OUT / "splash_android12.png")
    wordmark(INK).save(OUT / "splash_branding.png")
    wordmark(BONE).save(OUT / "splash_branding_dark.png")

    for path in sorted(OUT.glob("*.png")):
        print(f"{path.relative_to(ROOT)}  {Image.open(path).size}")


if __name__ == "__main__":
    main()
