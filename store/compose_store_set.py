#!/usr/bin/env python3
"""Compose the store image set for pelvicfloortrainer from real app captures.

Sources are the raw captures the test suite writes for the current build
(fastlane/screenshots/<locale>/raw/NN.png). Nothing here invents a screen: a
frame is a crop of a real capture inside a device outline, with one caption.

Outputs (all 24-bit RGB, no alpha):

  fastlane/screenshots/<apple-locale>/designed/           1320x2868, 10 frames
  fastlane/screenshots/<apple-locale>/designed-1179x2556/ 1179x2556, 10 frames
  fastlane/screenshots/<apple-locale>/ipad13/             2048x2732, 10 frames
  fastlane/screenshots/<apple-locale>/header.png          3840x1646
  fastlane/screenshots/<apple-locale>/search.png          3840x2560
  fastlane/metadata/android/<play-locale>/images/phoneScreenshots/designed/ 1080x1920, 8 frames
  fastlane/metadata/android/<play-locale>/images/featureGraphic.png         1024x500
  fastlane/metadata/android/<play-locale>/images/icon.png                   512x512

Caption rule (owner): no "free", no price, no discount, no therapeutic claim,
Latin digits only, no phone number, no RoidNet on the image.
"""

from __future__ import annotations

import argparse
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

SEA = (18, 86, 76)
DEEP = (6, 24, 21)
GLOW = (74, 156, 138)

FONT_LATIN_BOLD = os.path.join(ROOT, "assets/fonts/noto/NotoSans-Bold.ttf")
FONT_LATIN_REG = os.path.join(ROOT, "assets/fonts/noto/NotoSans-Regular.ttf")
FONT_AR_BOLD = os.path.join(ROOT, "assets/fonts/almarai/Almarai-ExtraBold.ttf")
FONT_AR_REG = os.path.join(ROOT, "assets/fonts/almarai/Almarai-Regular.ttf")

# locale -> (app name as it appears on the stores, direction, language tag)
LOCALES = {
    "en-US": ("Pelvic Floor Trainer", "ltr", "en"),
    "ar-SA": ("تمارين كيجل: قاع الحوض", "rtl", "ar"),
    "tr-TR": ("Pelvik Taban Egzersizleri", "ltr", "tr"),
}

# One entry per frame: the capture it is built from, and the caption per locale.
FRAMES = [
    {
        "source": "01",
        "en-US": ("Three sessions a day", "The dose, in the open"),
        "ar-SA": ("ثلاث جلسات في اليوم", "الجرعة واضحة من البداية"),
        "tr-TR": ("Günde üç seans", "Doz açıkça yazılı"),
    },
    {
        "source": "02",
        "en-US": ("Guided sessions, no screen needed", "Squeeze, rest, repeat"),
        "ar-SA": ("جلسات موجّهة بلا شاشة", "اقبضي، ارتاحي، أعيدي"),
        "tr-TR": ("Yönlendirilmiş seans, ekrana gerek yok", "Sık, dinlen, tekrarla"),
    },
    {
        "source": "03",
        "en-US": ("Twelve weeks, step by step", "Holds grow from 3 to 10 seconds"),
        "ar-SA": ("اثنا عشر أسبوعًا خطوة بخطوة", "القبضة تطول من 3 إلى 10 ثوانٍ"),
        "tr-TR": ("On iki hafta, adım adım", "Tutuş 3 saniyeden 10 saniyeye"),
    },
    {
        "source": "09",
        "en-US": ("One rest day every week", "Built into the twelve weeks"),
        "ar-SA": ("يوم راحة كل أسبوع", "داخل الأسابيع الاثني عشر"),
        "tr-TR": ("Her hafta bir dinlenme günü", "On iki haftanın içinde"),
    },
    {
        "source": "10",
        "en-US": ("Four paths", "Men, women, prenatal, postpartum"),
        "ar-SA": ("أربعة مسارات", "رجال، نساء، حمل، بعد الولادة"),
        "tr-TR": ("Dört yol", "Erkek, kadın, gebelik, doğum sonrası"),
    },
    {
        "source": "11",
        "en-US": ("Reminders at your own hours", "Three sessions, spaced out"),
        "ar-SA": ("تذكيرات في أوقاتك", "ثلاث جلسات متباعدة"),
        "tr-TR": ("Kendi saatlerinde hatırlatma", "Üç seans, aralıklı"),
    },
    {
        "source": "04",
        "en-US": ("A log that shows the change", "Leaks, pads, urgency, pain"),
        "ar-SA": ("سجل يُظهر التغيّر", "تسريب، فوط، إلحاح، ألم"),
        "tr-TR": ("Değişimi gösteren günlük", "Kaçak, ped, sıkışma, ağrı"),
    },
    {
        "source": "05",
        "en-US": ("A 12-week report to take with you", "For you and your pelvic health physio"),
        "ar-SA": ("تقرير 12 أسبوعًا تأخذه معك", "لك ولأخصائي قاع الحوض"),
        "tr-TR": ("Yanında götüreceğin 12 haftalık rapor", "Sana ve fizyoterapistine"),
    },
    {
        "source": "06",
        "en-US": ("Every claim has a source", "Quoted as written, with the link"),
        "ar-SA": ("كل معلومة لها مصدر", "منقولة كما هي مع الرابط"),
        "tr-TR": ("Her bilginin kaynağı var", "Yazıldığı gibi, bağlantısıyla"),
    },
    {
        "source": "08",
        "en-US": ("Three languages, four paths", "Switch whenever you like"),
        "ar-SA": ("ثلاث لغات وأربعة مسارات", "بدّلها وقت ما تشاء"),
        "tr-TR": ("Üç dil, dört yol", "İstediğin zaman değiştir"),
    },
]

# Play gets eight of the ten: the settings frame and the rest-day frame are the
# two the App Store carries on their own.
PLAY_SOURCES = ["01", "02", "03", "10", "11", "04", "05", "06"]


def font(path: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(path, size)


def background(w: int, h: int) -> Image.Image:
    img = Image.new("RGB", (w, h), DEEP)
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / max(1, h - 1)
        c = tuple(int(SEA[i] + (DEEP[i] - SEA[i]) * (t ** 0.85)) for i in range(3))
        d.line([(0, y), (w, y)], fill=c)
    # A soft light at the top, so the caption sits on something rather than on a
    # flat wall.
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    r = int(w * 0.95)
    cx, cy = w * 0.5, -int(h * 0.10)
    md.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(int(w * 0.10)))
    light = Image.new("RGB", (w, h), GLOW)
    return Image.composite(light, img, mask.point(lambda v: int(v * 0.42)))


def wrap(draw: ImageDraw.ImageDraw, text: str, f: ImageFont.FreeTypeFont,
         max_w: int, rtl: bool, lang: str) -> list[str]:
    words = text.split()
    lines: list[str] = []
    cur = ""
    for word in words:
        trial = word if not cur else cur + " " + word
        length = draw.textlength(trial, font=f, direction="rtl" if rtl else "ltr",
                                 language=lang)
        if length <= max_w or not cur:
            cur = trial
        else:
            lines.append(cur)
            cur = word
    if cur:
        lines.append(cur)
    return lines


def draw_text(draw, xy, text, f, fill, rtl, lang, anchor="ma", spacing=0):
    draw.text(xy, text, font=f, fill=fill, anchor=anchor,
              direction="rtl" if rtl else "ltr", language=lang)


def seam_top(screen: Image.Image, crop_h: int, slack: int = 90) -> int:
    """Where to start a crop of height crop_h so its bottom edge lands on a row
    with no text on it. A frame that slices a sentence in half is the defect
    this looks for; a seam inside whitespace is not a crop the eye can see."""
    grey = np.asarray(screen.convert("L"), dtype=np.int16)
    h, w = grey.shape
    crop_h = min(crop_h, h)
    band = grey[:, int(w * 0.04):int(w * 0.96)]
    spread = band.std(axis=1)
    lo = max(0, crop_h - slack)
    hi = min(h, crop_h + slack)
    if lo >= hi:
        return 0
    row = lo + int(spread[lo:hi].argmin())
    return max(0, min(row - crop_h, h - crop_h))


def rounded_mask(size, radius):
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1],
                                           radius=radius, fill=255)
    return mask


def device(img: Image.Image, screen: Image.Image, top: int, width: int,
           bezel: int, shadow: int = 0, top_pad: int = 0, bottom_pad: int = 0):
    """Paste the whole screen inside a device outline: nothing is cropped, so no
    word can be cut, and the frame ends above the bottom edge."""
    w, h = img.size
    x0 = (w - width) // 2
    y0 = top
    radius = int(width * 0.11)

    if shadow:
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle([x0 - bezel, y0 - bezel, x0 + width + bezel, h + radius],
                             radius=radius + bezel, fill=(0, 0, 0, 130))
        layer = layer.filter(ImageFilter.GaussianBlur(shadow))
        img.paste(Image.alpha_composite(img.convert("RGBA"), layer).convert("RGB"), (0, 0))

    bez = ImageDraw.Draw(img)
    bez.rounded_rectangle([x0 - bezel, y0 - bezel, x0 + width + bezel, h + radius],
                          radius=radius + bezel, fill=(10, 20, 18))

    inner_w = width
    screen_h = int(round(width * screen.size[1] / screen.size[0]))
    inner_h = screen_h + top_pad + bottom_pad
    # top_pad / bottom_pad: bands in the app's own colours above and below the
    # capture. The corner radius is cut out of the screen corners, and a
    # capture has no status bar or home-indicator inset, so the app bar and the
    # bottom buttons sit flush against those arcs and lose their corners. The
    # bands push the content clear of the arcs without cropping anything.
    src = screen.convert("RGB")
    panel = Image.new("RGB", (inner_w, inner_h), src.getpixel((src.size[0] // 2, 1)))
    ImageDraw.Draw(panel).rectangle(
        [0, inner_h - bottom_pad, inner_w, inner_h],
        fill=src.getpixel((src.size[0] // 2, src.size[1] - 2)))
    panel.paste(src.resize((inner_w, screen_h), Image.LANCZOS), (0, top_pad))
    mask = rounded_mask((inner_w, inner_h), radius)
    img.paste(panel, (x0, y0), mask)

    # No island drawn over the screen: at this width it sits on the app bar and
    # covers the app's own name, and a name half-covered is a defect.


def badge(img, text, y, f, rtl, lang):
    d = ImageDraw.Draw(img)
    w = img.size[0]
    pad_x = int(f.size * 0.9)
    pad_y = int(f.size * 0.55)
    tw = d.textlength(text, font=f, direction="rtl" if rtl else "ltr", language=lang)
    box_w = int(tw + pad_x * 2)
    box_h = int(f.size + pad_y * 2)
    x0 = (w - box_w) // 2
    d.rounded_rectangle([x0, y, x0 + box_w, y + box_h], radius=box_h // 2,
                        outline=(255, 255, 255, 235), width=max(2, f.size // 14))
    draw_text(d, (w // 2, y + box_h // 2), text, f, (255, 255, 255), rtl, lang, anchor="mm")


def compose_frame(screen_path: str, out_path: str, size, locale: str,
                  title: str, sub: str, top_pad_frac: float = 0.0,
                  bottom_pad_frac: float = 0.0, big: bool = False) -> None:
    w, h = size
    name, direction, lang = LOCALES[locale]
    rtl = direction == "rtl"

    bold = FONT_AR_BOLD if lang == "ar" else FONT_LATIN_BOLD
    reg = FONT_AR_REG if lang == "ar" else FONT_LATIN_REG

    img = background(w, h)
    draw = ImageDraw.Draw(img)

    compact = h / w < 1.95
    badge_f = font(bold, int(w * (0.0205 if compact else 0.0225)))
    badge_y = int(h * (0.026 if big else (0.030 if compact else 0.038)))
    badge(img, name, badge_y, badge_f, rtl, lang)

    # Headline: the biggest size that still fits in at most three lines.
    max_w = int(w * 0.88)
    size_px = int(w * (0.048 if big else (0.055 if compact else 0.062)))
    while size_px > int(w * 0.030):
        f = font(bold, size_px)
        lines = wrap(draw, title, f, max_w, rtl, lang)
        if len(lines) <= (2 if compact else 3):
            break
        size_px -= 2
    f = font(bold, size_px)
    line_h = int(size_px * 1.18)
    y = int(h * (0.062 if big else (0.075 if compact else 0.088)))
    for line in lines:
        draw_text(draw, (w // 2, y), line, f, (255, 255, 255), rtl, lang, anchor="ma")
        y += line_h

    sub_f = font(reg, int(w * (0.022 if big else (0.0255 if compact else 0.0285))))
    sub_y = y + int(h * 0.008)
    for line in wrap(draw, sub, sub_f, max_w, rtl, lang)[:1 if compact else 2]:
        draw_text(draw, (w // 2, sub_y), line, sub_f, (222, 234, 228), rtl, lang, anchor="ma")
        sub_y += int(sub_f.size * 1.30)

    screen = Image.open(screen_path)
    gap = int(h * (0.020 if big else (0.030 if compact else 0.035)))
    device_top = max(int(h * (0.155 if big else (0.20 if compact else 0.235))),
                     sub_y + gap)
    bottom_margin = int(h * (0.012 if big else 0.022))
    avail_h = h - device_top - bottom_margin
    cap_w = int(w * (0.92 if big else 0.80))
    pads = int(cap_w * (top_pad_frac + bottom_pad_frac))
    fit_w = int((avail_h - pads) * screen.size[0] / screen.size[1])
    dev_w = min(cap_w, fit_w)
    device(img, screen, device_top, dev_w, int(w * 0.011),
           shadow=int(w * 0.012), top_pad=int(dev_w * top_pad_frac),
           bottom_pad=int(dev_w * bottom_pad_frac))

    img.convert("RGB").save(out_path, "PNG")


def compose_banner(screen_paths, out_path, size, locale, title, sub, screens=1):
    """The App Store header and search banners: caption on the left, screens right."""
    w, h = size
    name, direction, lang = LOCALES[locale]
    rtl = direction == "rtl"
    bold = FONT_AR_BOLD if lang == "ar" else FONT_LATIN_BOLD
    reg = FONT_AR_REG if lang == "ar" else FONT_LATIN_REG

    img = background(w, h)
    draw = ImageDraw.Draw(img)

    text_w = int(w * (0.46 if screens > 1 else 0.52))
    left = int(w * 0.06) if not rtl else int(w * 0.94)
    anchor = "la" if not rtl else "ra"

    badge_f = font(bold, int(w * 0.0125))
    tw = draw.textlength(name, font=badge_f,
                         direction="rtl" if rtl else "ltr", language=lang)
    pad_x = int(badge_f.size * 0.9)
    pad_y = int(badge_f.size * 0.5)
    bx0 = left if not rtl else left - tw - pad_x * 2
    d = draw
    d.rounded_rectangle([bx0, int(h * 0.13), bx0 + tw + pad_x * 2,
                         int(h * 0.13) + badge_f.size + pad_y * 2],
                        radius=(badge_f.size + pad_y * 2) // 2,
                        outline=(255, 255, 255, 235), width=max(3, badge_f.size // 12))
    draw_text(d, (bx0 + (tw + pad_x * 2) / 2, int(h * 0.13) + (badge_f.size + pad_y * 2) / 2),
              name, badge_f, (255, 255, 255), rtl, lang, anchor="mm")

    size_px = int(w * 0.040)
    while size_px > int(w * 0.018):
        f = font(bold, size_px)
        lines = wrap(draw, title, f, text_w, rtl, lang)
        if len(lines) <= 3:
            break
        size_px -= 3
    f = font(bold, size_px)
    y = int(h * 0.30)
    for line in lines:
        draw_text(draw, (left, y), line, f, (255, 255, 255), rtl, lang, anchor=anchor)
        y += int(size_px * 1.2)

    # Where the text actually puts ink. The wrap width is only an upper bound, and
    # Arabic shaping makes the measured length a poor guide to the drawn width, so
    # the screens are placed clear of the real ink: a title can then never end up
    # behind a phone, in either direction.
    sub_f = font(reg, int(w * 0.0175))
    sub_lines = wrap(draw, sub, sub_f, text_w, rtl, lang)[:2]
    probe = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pd = ImageDraw.Draw(probe)
    py = int(h * 0.30)
    for line in lines:
        draw_text(pd, (left, py), line, f, (255, 255, 255, 255), rtl, lang, anchor=anchor)
        py += int(size_px * 1.2)
    py += int(h * 0.02)
    for line in sub_lines:
        draw_text(pd, (left, py), line, sub_f, (222, 234, 228, 255), rtl, lang, anchor=anchor)
        py += int(sub_f.size * 1.35)
    ink = probe.getbbox() or (left, 0, left, 0)

    y += int(h * 0.02)
    for line in sub_lines:
        draw_text(draw, (left, y), line, sub_f, (222, 234, 228), rtl, lang, anchor=anchor)
        y += int(sub_f.size * 1.35)

    # Screens on the other side, tilted in the eye's direction and running off
    # the bottom edge.
    screen_area_w = int(w * (0.50 if screens > 1 else 0.40))
    gap = int(w * 0.02)
    each = (screen_area_w - gap * (screens - 1)) // screens
    if rtl:
        # The right-hand text column runs from the right margin inwards, so the
        # screens keep their 6% margin only while they stay clear of the ink.
        start_x = min(int(w * 0.06), ink[0] - gap - screen_area_w)
    else:
        start_x = max(int(w * 0.52), ink[2] + gap)
    top = int(h * 0.22)
    for i, path in enumerate(screen_paths):
        sc = Image.open(path).convert("RGB")
        target_h = h - top + int(h * 0.10)
        scale = each / sc.size[0]
        crop_h = min(sc.size[1], int(target_h / scale))
        top_s = seam_top(sc, crop_h)
        sc = sc.crop((0, top_s, sc.size[0], top_s + crop_h))
        # The banner is shorter than a phone, so the screen is partial by
        # design; the seam keeps the cut on a line of whitespace.
        sc = sc.resize((each, int(sc.size[1] * scale)), Image.LANCZOS)
        x = start_x + i * (each + gap)
        panel = Image.new("RGB", sc.size, (10, 20, 18))
        panel.paste(sc, (0, 0))
        mask = rounded_mask(sc.size, int(each * 0.10))
        ImageDraw.Draw(mask).rectangle([0, sc.size[1] - int(each * 0.12), sc.size[0], sc.size[1]], fill=255)
        img.paste(panel, (x, top), mask)

    img.convert("RGB").save(out_path, "PNG")


def compose_feature_graphic(screen_path, out_path, size, locale, title, sub):
    w, h = size
    name, direction, lang = LOCALES[locale]
    rtl = direction == "rtl"
    bold = FONT_AR_BOLD if lang == "ar" else FONT_LATIN_BOLD
    reg = FONT_AR_REG if lang == "ar" else FONT_LATIN_REG

    img = background(w, h)
    draw = ImageDraw.Draw(img)

    # Title block on one side, one real screen on the other, both inside 1024x500.
    text_w = int(w * 0.56)
    left = int(w * 0.05) if not rtl else int(w * 0.95)
    anchor = "la" if not rtl else "ra"

    title_f = font(bold, int(h * 0.125))
    title = name
    y = int(h * 0.20)
    for line in wrap(draw, title, title_f, text_w, rtl, lang)[:2]:
        draw_text(draw, (left, y), line, title_f, (255, 255, 255), rtl, lang, anchor=anchor)
        y += int(title_f.size * 1.18)

    sub_f = font(reg, int(h * 0.062))
    for line in wrap(draw, sub, sub_f, text_w, rtl, lang)[:1]:
        draw_text(draw, (left, y + int(h * 0.02)), line, sub_f, (222, 234, 228), rtl, lang, anchor=anchor)

    sc = Image.open(screen_path).convert("RGB")
    panel_w = int(w * 0.34)
    scale = panel_w / sc.size[0]
    crop_h = min(sc.size[1], int((h * 1.02) / scale))
    top = seam_top(sc, crop_h)
    sc = sc.crop((0, top, sc.size[0], top + crop_h))
    sc = sc.resize((panel_w, int(sc.size[1] * scale)), Image.LANCZOS)
    x = int(w * 0.62) if not rtl else int(w * 0.04)
    mask = rounded_mask(sc.size, int(panel_w * 0.09))
    ImageDraw.Draw(mask).rectangle([0, sc.size[1] - int(panel_w * 0.1), sc.size[0], sc.size[1]], fill=255)
    img.paste(sc, (x, int(h * 0.06)), mask)

    img.convert("RGB").save(out_path, "PNG")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=ROOT)
    ap.add_argument("--only", default="", help="comma list of locales to build")
    args = ap.parse_args()

    root = args.root
    only = [s for s in args.only.split(",") if s]

    for locale in LOCALES:
        if only and locale not in only:
            continue
        raw = os.path.join(root, "fastlane/screenshots", locale, "raw")
        for out_dir, size in (
            (os.path.join(root, "fastlane/screenshots", locale, "designed"), (1320, 2868)),
            (os.path.join(root, "fastlane/screenshots", locale, "designed-1179x2556"), (1179, 2556)),
        ):
            os.makedirs(out_dir, exist_ok=True)
            for i, frame in enumerate(FRAMES, start=1):
                title, sub = frame[locale]
                compose_frame(os.path.join(raw, f"{frame['source']}.png"),
                              os.path.join(out_dir, f"{i:02d}.png"), size, locale, title, sub)

        # iPad set: same ten frames and captions, 2048x2732, from the iPad
        # captures. The app has no tablet layout, so these show the phone
        # layout on the iPad canvas, which is what the build renders.
        ipad_raw = os.path.join(root, "fastlane/screenshots", locale, "ipad13-raw")
        ipad_out = os.path.join(root, "fastlane/screenshots", locale, "ipad13")
        os.makedirs(ipad_out, exist_ok=True)
        for i, frame in enumerate(FRAMES, start=1):
            title, sub = frame[locale]
            compose_frame(os.path.join(ipad_raw, f"{frame['source']}.png"),
                          os.path.join(ipad_out, f"{i:02d}.png"), (2048, 2732),
                          locale, title, sub, top_pad_frac=0.050,
                          bottom_pad_frac=0.045, big=True)

        # App Store header and search art.
        compose_banner([os.path.join(raw, "01.png"), os.path.join(raw, "02.png")],
                       os.path.join(root, "fastlane/screenshots", locale, "header.png"),
                       (3840, 1646), locale, *FRAMES[0][locale], screens=2)
        compose_banner([os.path.join(raw, "01.png")],
                       os.path.join(root, "fastlane/screenshots", locale, "search.png"),
                       (3840, 2560), locale, *FRAMES[0][locale], screens=1)

    for play_locale in ("en-US", "ar", "tr-TR"):
        apple_locale = {"en-US": "en-US", "ar": "ar-SA", "tr-TR": "tr-TR"}[play_locale]
        raw = os.path.join(root, "fastlane/screenshots", apple_locale, "raw")
        out_dir = os.path.join(root, "fastlane/metadata/android", play_locale,
                               "images/phoneScreenshots/designed")
        os.makedirs(out_dir, exist_ok=True)
        by_source = {f["source"]: f for f in FRAMES}
        for i, src in enumerate(PLAY_SOURCES, start=1):
            title, sub = by_source[src][apple_locale]
            compose_frame(os.path.join(raw, f"{src}.png"),
                          os.path.join(out_dir, f"{i:02d}.png"), (1080, 1920),
                          apple_locale, title, sub)
        compose_feature_graphic(os.path.join(raw, "01.png"),
                                os.path.join(root, "fastlane/metadata/android", play_locale,
                                             "images/featureGraphic.png"),
                                (1024, 500), apple_locale, *FRAMES[0][apple_locale])


if __name__ == "__main__":
    main()
