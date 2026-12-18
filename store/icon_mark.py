"""The app's mark: a bowl with the lift rising out of it.

One flat mass, no strokes: a U-shaped bowl with a filled dot above it. At 48 px
a stroke-built mark closes up; this one keeps two shapes and a gap at every
size. Drawn in fractions of `size`, so the same code is correct at 48 and 1024.

`store/make_icons.py` renders every launcher and store icon from one 1024
canvas. The tile colours are the app's own (lib/core/theme/app_theme.dart): sea
ground, warm paper mark.
"""

from PIL import Image, ImageDraw

# lib/core/theme/app_theme.dart: sea (ground) and paper (mark).
PALETTE = {
    'top': (0x0B, 0x3A, 0x33),
    'bottom': (0x12, 0x56, 0x4C),
    'accent': (0xF4, 0xF6, 0xF1),
}


def draw(d, size, accent):
    """The mark: a lift over a base. A chevron, and the floor it lifts from."""
    S = 4
    n = size * S
    cx = n * 0.5

    mask = Image.new("L", (n, n), 0)
    m = ImageDraw.Draw(mask)

    w = 0.115 * n                             # arm thickness
    apex = (cx, 0.300 * n)
    left = (0.255 * n, 0.545 * n)
    right = (0.745 * n, 0.545 * n)
    m.line([left, apex, right], fill=255, width=int(w), joint="curve")
    for pt in (left, apex, right):            # rounded caps, filled not stroked
        m.ellipse([pt[0] - w / 2, pt[1] - w / 2, pt[0] + w / 2, pt[1] + w / 2], fill=255)

    bar_top, bar_bot = 0.700 * n, 0.775 * n   # the floor: a rounded bar
    m.rounded_rectangle([0.235 * n, bar_top, 0.765 * n, bar_bot],
                        radius=(bar_bot - bar_top) / 2, fill=255)

    mask = mask.resize((size, size), Image.LANCZOS)
    base = getattr(d, "_image", None) or d.im
    base.paste(Image.new("RGBA", (size, size), tuple(accent) + (255,)), (0, 0), mask)
