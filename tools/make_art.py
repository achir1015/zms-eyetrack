#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""資料助秘眼動追蹤：程式產生所有圖片（原創，無版權問題）。

* 程式圖示：資料助秘（藍綠圓角方塊＋「資料助秘」字樣）＋眼睛與注視光點 → icon.png、platform/icon*.png、platform/icon.ico
* App 圖示：assets/icons/<id>.png（圓形漸層＋白色線條圖案，256×256，透明背景）
* 側邊分頁圖示：assets/icons/tab_*.png
* 虛擬測試用範例圖片：assets/samples/heat_*.png（注視熱點用）、assets/samples/photo_*.png（範例相簿）
用法：python -I tools/make_art.py
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT = str(ROOT / "assets" / "fonts" / "NotoSansTC.ttf")
ICONS = ROOT / "assets" / "icons"
SAMPLES = ROOT / "assets" / "samples"


def font(size, bold=True):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([700 if bold else 400])
    except Exception:
        pass
    return f


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def vgrad(w, h, top, bottom):
    im = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(im)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=lerp(top, bottom, y / max(1, h - 1)) + (255,))
    return im


# ------------------------------------------------------------------ 程式圖示
def app_icon():
    S = 1024
    bg = vgrad(S, S, (24, 150, 160), (12, 70, 96))
    d = ImageDraw.Draw(bg)
    # 柔和光暈
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([160, 120, 860, 760], fill=(140, 240, 235, 90))
    bg = Image.alpha_composite(bg, glow.filter(ImageFilter.GaussianBlur(90)))
    d = ImageDraw.Draw(bg)
    # 眼睛（杏仁形）
    eye = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ed = ImageDraw.Draw(eye)
    cx, cy, ew, eh = 512, 420, 380, 220
    pts = []
    for i in range(181):
        t = math.pi * i / 180
        pts.append((cx - ew * math.cos(t), cy - eh * math.sin(t) ** 1.25))
    for i in range(181):
        t = math.pi * i / 180
        pts.append((cx + ew * math.cos(t), cy + eh * math.sin(t) ** 1.25))
    ed.polygon(pts, fill=(250, 252, 252, 255))
    # 虹膜＋瞳孔
    for r, c in ((150, (30, 170, 190)), (120, (20, 120, 150)), (66, (12, 26, 36))):
        ed.ellipse([cx - r, cy - r, cx + r, cy + r], fill=c + (255,))
    ed.ellipse([cx + 22, cy - 70, cx + 70, cy - 22], fill=(255, 255, 255, 235))
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    eye2 = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    eye2.paste(eye, (0, 0), mask)
    sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sh.paste((0, 0, 0, 90), mask=mask.filter(ImageFilter.GaussianBlur(18)))
    bg = Image.alpha_composite(bg, sh.transform((S, S), Image.AFFINE, (1, 0, 0, 0, 1, -14)))
    bg = Image.alpha_composite(bg, eye2)
    d = ImageDraw.Draw(bg)
    # 注視光點與掃視軌跡
    for i, (x, y, r) in enumerate([(250, 690, 18), (380, 640, 24), (560, 700, 30), (760, 650, 40)]):
        d.ellipse([x - r - 14, y - r - 14, x + r + 14, y + r + 14], fill=(255, 210, 80, 70))
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 196, 60, 255))
    d.line([(250, 690), (380, 640), (560, 700), (760, 650)], fill=(255, 225, 140, 200), width=8)
    # 字樣
    f = font(150)
    t = "資料助秘"
    w = d.textlength(t, font=f)
    d.text(((S - w) / 2 + 4, 776 + 5), t, font=f, fill=(0, 40, 50, 120))
    d.text(((S - w) / 2, 776), t, font=f, fill=(255, 255, 255, 255))
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, S - 1, S - 1], 220, fill=255)
    img.paste(bg, (0, 0), m)
    (ROOT / "platform").mkdir(exist_ok=True)
    (ROOT / "docs").mkdir(exist_ok=True)
    img.resize((256, 256), Image.LANCZOS).save(ROOT / "icon.png")
    img.resize((512, 512), Image.LANCZOS).save(ROOT / "docs" / "icon.png")
    for s in (16, 32, 48, 64, 128, 180, 192, 256, 512, 1024):
        img.resize((s, s), Image.LANCZOS).save(ROOT / "platform" / f"icon_{s}.png")
    img.save(ROOT / "platform" / "icon.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    img.resize((256, 256), Image.LANCZOS).save(ROOT / "server" / "web" / "icon.png")


# ------------------------------------------------------------------ App 圖示（原創線條圖案）
W = (255, 255, 255, 255)


def g_tutor(d, s):
    d.rounded_rectangle([s * .2, s * .24, s * .8, s * .68], s * .1, fill=W)
    d.polygon([(s * .32, s * .66), (s * .3, s * .82), (s * .46, s * .67)], fill=W)
    d.polygon([(s * .43, s * .34), (s * .43, s * .58), (s * .62, s * .46)], fill=(240, 120, 40, 255))


def g_calib(d, s):
    c = s / 2
    for r, w in ((.3, 10), (.18, 10)):
        d.ellipse([c - s * r, c - s * r, c + s * r, c + s * r], outline=W, width=w)
    d.ellipse([c - 12, c - 12, c + 12, c + 12], fill=W)
    for a, b in (((c, s * .12), (c, s * .28)), ((c, s * .72), (c, s * .88)), ((s * .12, c), (s * .28, c)), ((s * .72, c), (s * .88, c))):
        d.line([a, b], fill=W, width=10)


def g_bubble(d, s):
    for x, y, r in ((.38, .58, .2), (.66, .36, .14), (.7, .7, .09)):
        d.ellipse([s * (x - r), s * (y - r), s * (x + r), s * (y + r)], outline=W, width=9)
        d.arc([s * (x - r * .6), s * (y - r * .6), s * (x + r * .2), s * (y + r * .2)], 190, 260, fill=W, width=8)


def g_follow(d, s):
    d.ellipse([s * .16, s * .3, s * .84, s * .7], outline=W, width=9)
    d.ellipse([s * .62, s * .22, s * .84, s * .44], fill=W)
    d.ellipse([s * .4, s * .42, s * .56, s * .58], fill=(255, 255, 255, 170))


def g_heat(d, s):
    blob = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    bd = ImageDraw.Draw(blob)
    for x, y, r, c in ((.42, .55, .26, (255, 230, 120)), (.62, .42, .2, (255, 255, 200)), (.45, .55, .12, (255, 255, 255))):
        bd.ellipse([s * (x - r), s * (y - r), s * (x + r), s * (y + r)], fill=c + (230,))
    blob = blob.filter(ImageFilter.GaussianBlur(10))
    return blob


def g_demo(d, s):
    for i, (y, k) in enumerate(((.32, .62), (.5, .36), (.68, .54))):
        d.line([(s * .2, s * y), (s * .8, s * y)], fill=(255, 255, 255, 150), width=10)
        d.line([(s * .2, s * y), (s * k, s * y)], fill=W, width=10)
        d.ellipse([s * k - 18, s * y - 18, s * k + 18, s * y + 18], fill=W)


def g_photos(d, s):
    d.rounded_rectangle([s * .18, s * .24, s * .82, s * .76], 22, outline=W, width=10)
    d.polygon([(s * .22, s * .72), (s * .42, s * .46), (s * .56, s * .62), (s * .64, s * .54), (s * .78, s * .72)], fill=W)
    d.ellipse([s * .6, s * .32, s * .72, s * .44], fill=W)


def g_music(d, s):
    d.line([(s * .4, s * .28), (s * .4, s * .66)], fill=W, width=12)
    d.line([(s * .66, s * .22), (s * .66, s * .6)], fill=W, width=12)
    d.polygon([(s * .4, s * .26), (s * .66, s * .2), (s * .66, s * .32), (s * .4, s * .38)], fill=W)
    d.ellipse([s * .24, s * .6, s * .42, s * .74], fill=W)
    d.ellipse([s * .5, s * .54, s * .68, s * .68], fill=W)


def g_memo(d, s):
    d.rounded_rectangle([s * .24, s * .18, s * .76, s * .82], 20, fill=W)
    for y in (.36, .48, .6, .72):
        d.line([(s * .33, s * y), (s * .67, s * y)], fill=(200, 160, 30, 255), width=8)
    d.rectangle([s * .24, s * .18, s * .76, s * .28], fill=(250, 200, 50, 255))


def g_search(d, s):
    d.ellipse([s * .2, s * .2, s * .6, s * .6], outline=W, width=14)
    d.line([(s * .55, s * .55), (s * .78, s * .78)], fill=W, width=20)


def g_clock(d, s):
    c = s / 2
    d.ellipse([s * .18, s * .18, s * .82, s * .82], outline=W, width=12)
    d.line([(c, c), (c, s * .3)], fill=W, width=12)
    d.line([(c, c), (s * .66, s * .58)], fill=W, width=12)
    d.ellipse([c - 12, c - 12, c + 12, c + 12], fill=W)


def g_account(d, s):
    d.ellipse([s * .36, s * .18, s * .64, s * .46], fill=W)
    d.pieslice([s * .2, s * .5, s * .8, s * 1.1], 180, 360, fill=W)


def g_report(d, s):
    for i, h in enumerate((.3, .5, .4, .62)):
        x = s * (.22 + i * .15)
        d.rounded_rectangle([x, s * (.8 - h), x + s * .1, s * .8], 8, fill=W)
    d.line([(s * .18, s * .82), (s * .82, s * .82)], fill=W, width=8)


def g_settings(d, s):
    c = s / 2
    for i in range(8):
        a = i * math.pi / 4
        x, y = c + math.cos(a) * s * .27, c + math.sin(a) * s * .27
        d.ellipse([x - s * .08, y - s * .08, x + s * .08, y + s * .08], fill=W)
    d.ellipse([c - s * .26, c - s * .26, c + s * .26, c + s * .26], fill=W)
    d.ellipse([c - s * .11, c - s * .11, c + s * .11, c + s * .11], fill=(110, 116, 124, 255))


def g_about(d, s):
    c = s / 2
    d.ellipse([s * .2, s * .2, s * .8, s * .8], outline=W, width=11)
    d.ellipse([c - 13, s * .3, c + 13, s * .3 + 26], fill=W)
    d.rounded_rectangle([c - 11, s * .44, c + 11, s * .7], 8, fill=W)


def g_env(d, s):
    d.rounded_rectangle([s * .2, s * .2, s * .8, s * .8], 26, outline=W, width=10)
    d.line([(s * .5, s * .2), (s * .5, s * .8)], fill=W, width=8)
    d.line([(s * .2, s * .5), (s * .8, s * .5)], fill=W, width=8)
    d.ellipse([s * .58, s * .27, s * .72, s * .41], fill=(255, 230, 140, 255))


def g_keyboard(d, s):
    d.rounded_rectangle([s * .14, s * .3, s * .86, s * .72], 18, outline=W, width=9)
    for r in range(2):
        for k in range(5):
            x = s * (.22 + k * .12)
            y = s * (.38 + r * .12)
            d.rounded_rectangle([x, y, x + s * .08, y + s * .08], 5, fill=W)
    d.rounded_rectangle([s * .3, s * .62, s * .7, s * .67], 4, fill=W)


def g_recorder(d, s):
    d.ellipse([s * .16, s * .3, s * .4, s * .54], fill=(255, 70, 70, 255))
    d.ellipse([s * .16, s * .3, s * .4, s * .54], outline=W, width=8)
    pts = [(s * .46, s * .42)]
    for i, h in enumerate((.12, -.18, .22, -.1, .16, -.06)):
        pts.append((s * (.5 + i * .055), s * (.42 - h)))
    pts.append((s * .84, s * .42))
    d.line(pts, fill=W, width=9, joint="curve")
    for y in (.64, .74):
        d.line([(s * .2, s * y), (s * .8, s * y)], fill=(255, 255, 255, 170), width=8)


def g_snake(d, s):
    import math
    pts = []
    for i in range(40):
        t = i / 39
        pts.append((s * (.18 + t * .58), s * (.62 + math.sin(t * math.pi * 2.2) * .14)))
    for i, (x, y) in enumerate(pts):
        r = s * (.035 + .045 * i / 39)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, 255))
    hx, hy = pts[-1]
    d.ellipse([hx - s * .1, hy - s * .1, hx + s * .1, hy + s * .1], fill=(255, 255, 255, 255))
    for ex in (-.035, .035):
        d.ellipse([hx + s * ex - s * .02, hy - s * .05, hx + s * ex + s * .02, hy - s * .01], fill=(20, 60, 40, 255))
    d.ellipse([s * .62, s * .2, s * .76, s * .34], fill=(255, 120, 80, 255))
    d.line([(s * .69, s * .2), (s * .71, s * .14)], fill=(255, 255, 255, 255), width=6)


WH = (255, 255, 255, 255)


def g_eyestar(d, s):
    # 太空船＋鎖定光圈＋星星
    d.ellipse([s * .55, s * .2, s * .8, s * .45], outline=WH, width=10)
    d.line([(s * .675, s * .14), (s * .675, s * .24)], fill=WH, width=8)
    d.line([(s * .675, s * .41), (s * .675, s * .51)], fill=WH, width=8)
    d.polygon([(s * .2, s * .82), (s * .38, s * .52), (s * .56, s * .82), (s * .38, s * .74)], fill=WH)
    d.line([(s * .4, s * .56), (s * .63, s * .36)], fill=(120, 255, 255, 255), width=8)
    for x, y in ((.22, .25), (.32, .4), (.82, .7), (.7, .85)):
        d.ellipse([s * x - 8, s * y - 8, s * x + 8, s * y + 8], fill=WH)


def g_eyerace(d, s):
    # 山＋彎道＋小賽車
    d.polygon([(s * .1, s * .55), (s * .32, s * .22), (s * .5, s * .48), (s * .66, s * .28), (s * .9, s * .55)], fill=(255, 255, 255, 140))
    d.arc([s * .14, s * .42, s * .86, s * .98], 190, 350, fill=WH, width=26)
    d.rounded_rectangle([s * .52, s * .5, s * .74, s * .62], 12, fill=(255, 80, 70, 255))
    for x in (.56, .7):
        d.ellipse([s * x - 16, s * .6 - 16, s * x + 16, s * .6 + 16], fill=(30, 30, 30, 255))


def g_eyefly(d, s):
    # 飛機穿過光圈，下方山脈
    d.ellipse([s * .5, s * .16, s * .84, s * .5], outline=(255, 230, 120, 255), width=12)
    d.polygon([(s * .18, s * .62), (s * .62, s * .36), (s * .66, s * .4), (s * .3, s * .66)], fill=WH)
    d.polygon([(s * .38, s * .52), (s * .3, s * .38), (s * .36, s * .37), (s * .48, s * .48)], fill=WH)
    d.polygon([(s * .38, s * .54), (s * .48, s * .7), (s * .42, s * .72), (s * .32, s * .58)], fill=WH)
    d.polygon([(s * .1, s * .86), (s * .32, s * .66), (s * .5, s * .8), (s * .68, s * .62), (s * .92, s * .86)], fill=(255, 255, 255, 160))


def g_eyetruck(d, s):
    # 卡車車頭＋後視鏡
    d.rounded_rectangle([s * .24, s * .3, s * .7, s * .74], 22, fill=WH)
    d.rounded_rectangle([s * .3, s * .36, s * .64, s * .52], 10, fill=(60, 120, 170, 255))
    d.rectangle([s * .7, s * .42, s * .76, s * .45], fill=WH)
    d.rounded_rectangle([s * .74, s * .34, s * .84, s * .52], 8, fill=(255, 210, 80, 255))
    for x in (.33, .61):
        d.ellipse([s * x - 28, s * .74 - 28, s * x + 28, s * .74 + 28], fill=(40, 40, 40, 255))
        d.ellipse([s * x - 10, s * .74 - 10, s * x + 10, s * .74 + 10], fill=WH)


def g_eyesign(d, s):
    # 紅邊三角警告標誌＋八角「停」
    d.polygon([(s * .3, s * .2), (s * .56, s * .66), (s * .04 + s * .0, s * .66)], fill=(225, 40, 40, 255))
    d.polygon([(s * .3, s * .32), (s * .47, s * .61), (s * .13, s * .61)], fill=WH)
    d.text((s * .3, s * .5), "!", font=font(int(s * .2)), fill=(20, 20, 20, 255), anchor="mm")
    import math as _m
    cx, cy, r = s * .66, s * .6, s * .24
    oc = [(cx + r * _m.cos(_m.radians(22.5 + 45 * k)), cy + r * _m.sin(_m.radians(22.5 + 45 * k))) for k in range(8)]
    d.polygon(oc, fill=WH)
    oc2 = [(cx + r * .86 * _m.cos(_m.radians(22.5 + 45 * k)), cy + r * .86 * _m.sin(_m.radians(22.5 + 45 * k))) for k in range(8)]
    d.polygon(oc2, fill=(215, 30, 30, 255))
    d.text((cx, cy), "停", font=font(int(s * .2)), fill=WH, anchor="mm")


APPS = [
    ("tutor", (255, 168, 60), (232, 96, 30), g_tutor),
    ("calib", (40, 200, 190), (14, 120, 140), g_calib),
    ("bubble", (255, 120, 170), (210, 50, 120), g_bubble),
    ("follow", (90, 160, 255), (40, 80, 210), g_follow),
    ("heat", (255, 110, 70), (200, 30, 60), g_heat),
    ("recorder", (90, 100, 120), (40, 44, 60), g_recorder),
    ("demo", (170, 110, 250), (100, 50, 200), g_demo),
    ("photos", (120, 210, 120), (30, 140, 100), g_photos),
    ("music", (250, 90, 110), (200, 30, 80), g_music),
    ("memo", (255, 225, 110), (240, 180, 40), g_memo),
    ("search", (110, 220, 160), (20, 150, 110), g_search),
    ("snake", (120, 210, 90), (30, 120, 60), g_snake),
    ("eyestar", (90, 90, 200), (20, 20, 70), g_eyestar),
    ("eyerace", (110, 200, 120), (30, 110, 70), g_eyerace),
    ("eyefly", (100, 190, 255), (30, 90, 190), g_eyefly),
    ("eyetruck", (255, 170, 80), (210, 90, 40), g_eyetruck),
    ("eyesign", (90, 140, 230), (30, 60, 150), g_eyesign),
    ("clock", (70, 76, 90), (24, 26, 34), g_clock),
    ("keyboard", (120, 190, 220), (50, 110, 160), g_keyboard),
    ("account", (130, 150, 180), (70, 86, 120), g_account),
    ("report", (90, 210, 200), (20, 130, 150), g_report),
    ("settings", (168, 174, 182), (100, 106, 116), g_settings),
    ("env", (120, 200, 240), (60, 120, 200), g_env),
    ("about", (80, 120, 200), (30, 60, 140), g_about),
]


def app_icons():
    ICONS.mkdir(parents=True, exist_ok=True)
    S = 512
    for name, top, bot, fn in APPS:
        bg = vgrad(S, S, top, bot)
        hl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        ImageDraw.Draw(hl).ellipse([S * .12, S * .02, S * .88, S * .5], fill=(255, 255, 255, 60))
        bg = Image.alpha_composite(bg, hl.filter(ImageFilter.GaussianBlur(30)))
        layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        out = fn(ImageDraw.Draw(layer), S)
        if isinstance(out, Image.Image):
            layer = out
        sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        sh.paste((0, 0, 0, 70), mask=layer.split()[3].filter(ImageFilter.GaussianBlur(8)))
        bg = Image.alpha_composite(bg, sh.transform((S, S), Image.AFFINE, (1, 0, 0, 0, 1, -6)))
        bg = Image.alpha_composite(bg, layer)
        m = Image.new("L", (S, S), 0)
        ImageDraw.Draw(m).ellipse([4, 4, S - 5, S - 5], fill=255)
        # 玻璃邊框
        ring = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        ImageDraw.Draw(ring).ellipse([6, 6, S - 7, S - 7], outline=(255, 255, 255, 120), width=8)
        bg = Image.alpha_composite(bg, ring)
        img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        img.paste(bg, (0, 0), m)
        img.resize((256, 256), Image.LANCZOS).save(ICONS / f"{name}.png")
    # 側邊分頁圖示（白色線條，透明背景）
    S = 128
    tabs = {}
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for x in (30, 70):
        for y in (30, 70):
            d.rounded_rectangle([x, y, x + 28, y + 28], 8, fill=W)
    tabs["apps"] = im
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(16, 100), (50, 46), (70, 74), (84, 58), (112, 100)], fill=W)
    d.ellipse([82, 22, 106, 46], fill=W)
    tabs["env"] = im
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([44, 18, 84, 58], fill=W)
    d.pieslice([24, 64, 104, 144], 180, 360, fill=W)
    tabs["user"] = im
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([18, 18, 110, 110], outline=W, width=9)
    d.polygon([(52, 40), (52, 88), (92, 64)], fill=W)
    tabs["tutor"] = im
    for k, v in tabs.items():
        v.save(ICONS / f"tab_{k}.png")


# ------------------------------------------------------------------ 虛擬測試用範例圖片
def heat_samples():
    SAMPLES.mkdir(parents=True, exist_ok=True)
    W_, H_ = 1200, 750
    # 1 客廳照片（插畫）
    im = vgrad(W_, H_, (236, 228, 214), (214, 200, 182))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 520, W_, H_], fill=(150, 108, 76))
    for x in range(0, W_, 120):
        d.line([(x, 520), (x - 60, H_)], fill=(130, 92, 64), width=3)
    d.rectangle([760, 90, 1100, 380], fill=(160, 205, 235))
    d.polygon([(760, 300), (860, 220), (950, 280), (1020, 230), (1100, 290), (1100, 380), (760, 380)], fill=(110, 160, 120))
    d.rectangle([752, 82, 1108, 388], outline=(250, 250, 248), width=14)
    d.line([(930, 90), (930, 380)], fill=(250, 250, 248), width=10)
    d.rounded_rectangle([90, 340, 640, 560], 40, fill=(90, 120, 150))
    d.rounded_rectangle([60, 300, 140, 560], 30, fill=(80, 108, 136))
    d.rounded_rectangle([590, 300, 670, 560], 30, fill=(80, 108, 136))
    for x in (150, 300, 450):
        d.rounded_rectangle([x, 300, x + 140, 400], 24, fill=(110, 140, 170))
    d.ellipse([260, 330, 330, 390], fill=(240, 190, 80))
    d.rounded_rectangle([250, 590, 560, 640], 14, fill=(120, 80, 50))
    d.ellipse([360, 560, 440, 600], fill=(240, 240, 236))
    d.rectangle([1120 - 40, 430, 1150, 600], fill=(120, 86, 60))
    d.ellipse([1040, 330, 1190, 470], fill=(70, 140, 80))
    d.line([(560, 80), (560, 200)], fill=(80, 80, 80), width=4)
    d.polygon([(500, 200), (620, 200), (590, 250), (530, 250)], fill=(250, 220, 150))
    d.rectangle([180, 120, 460, 270], fill=(250, 250, 246))
    d.rectangle([196, 136, 444, 254], fill=(120, 170, 200))
    d.ellipse([360, 150, 420, 210], fill=(250, 210, 90))
    im.convert("RGB").save(SAMPLES / "heat_room.png")
    # 2 海報設計
    im = vgrad(W_, H_, (30, 40, 70), (12, 18, 34))
    d = ImageDraw.Draw(im)
    d.text((80, 60), "眼動追蹤體驗日", font=font(96), fill=(255, 220, 120))
    d.text((84, 190), "用眼睛看、用手指捏　就能操作空間介面", font=font(40, False), fill=(220, 230, 240))
    d.ellipse([700, 260, 1100, 660], fill=(40, 170, 190))
    d.ellipse([800, 360, 1000, 560], fill=(12, 30, 44))
    d.ellipse([880, 390, 930, 440], fill=(255, 255, 255))
    for i, t in enumerate(["▸ 眼動校正", "▸ 注視熱點分析", "▸ 注視練習遊戲", "▸ 控制元件示範"]):
        d.text((100, 320 + i * 72), t, font=font(44), fill=(255, 255, 255))
    d.rounded_rectangle([100, 620, 520, 700], 40, fill=(255, 180, 60))
    d.text((150, 632), "立即報名", font=font(44), fill=(30, 30, 40))
    im.convert("RGB").save(SAMPLES / "heat_poster.png")
    # 3 網頁畫面
    im = Image.new("RGB", (W_, H_), (246, 247, 249))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, W_, 80], fill=(20, 110, 120))
    d.text((30, 14), "資料助秘商店", font=font(40), fill=(255, 255, 255))
    for i, t in enumerate(["首頁", "商品", "優惠", "聯絡我們"]):
        d.text((640 + i * 135, 22), t, font=font(30, False), fill=(230, 245, 245))
    d.rounded_rectangle([30, 110, 1170, 340], 20, fill=(255, 236, 200))
    d.text((70, 150), "冬季特賣　全館八折", font=font(64), fill=(180, 80, 20))
    d.text((74, 250), "限時三天，會員再享免運", font=font(34, False), fill=(120, 80, 40))
    d.ellipse([880, 130, 1080, 330], fill=(250, 180, 80))
    for i in range(4):
        x = 30 + i * 290
        d.rounded_rectangle([x, 370, x + 270, 720], 18, fill=(255, 255, 255), outline=(220, 224, 228), width=2)
        d.rounded_rectangle([x + 16, 386, x + 254, 560], 12, fill=[(200, 230, 240), (230, 210, 240), (210, 240, 210), (250, 225, 210)][i])
        d.text((x + 20, 580), ["保溫杯", "毛毯", "香氛蠟燭", "暖暖包"][i], font=font(36), fill=(40, 44, 50))
        d.text((x + 20, 640), ["NT$ 490", "NT$ 890", "NT$ 350", "NT$ 120"][i], font=font(32, False), fill=(200, 60, 40))
    im.save(SAMPLES / "heat_web.png")


def photos():
    rng = random.Random(7)
    palettes = [((250, 180, 120), (120, 90, 160), (60, 50, 90), "晚霞山稜"),
                ((150, 210, 240), (230, 240, 250), (70, 140, 90), "草原藍天"),
                ((20, 30, 70), (80, 60, 120), (20, 24, 40), "星空湖畔"),
                ((255, 220, 160), (250, 150, 110), (40, 90, 110), "海邊日出"),
                ((200, 225, 235), (240, 245, 248), (90, 110, 120), "雲海山頭"),
                ((120, 190, 120), (210, 235, 190), (40, 100, 60), "竹林小徑"),
                ((240, 200, 210), (250, 235, 240), (150, 90, 110), "櫻花步道"),
                ((60, 90, 140), (150, 190, 220), (30, 50, 80), "藍色港灣")]
    names = []
    for i, (top, mid, ground, title) in enumerate(palettes):
        W_, H_ = 1280, 800
        im = vgrad(W_, H_, top, mid)
        d = ImageDraw.Draw(im)
        if i == 2:
            for _ in range(260):
                x, y, r = rng.randint(0, W_), rng.randint(0, 520), rng.choice((1, 1, 2, 3))
                d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 240))
        sx, sy = rng.randint(200, 1080), rng.randint(120, 320)
        if i != 2:
            d.ellipse([sx - 70, sy - 70, sx + 70, sy + 70], fill=lerp(top, (255, 255, 230), .7))
        else:
            d.ellipse([sx - 50, sy - 50, sx + 50, sy + 50], fill=(250, 246, 220))
            d.ellipse([sx - 30, sy - 60, sx + 70, sy + 40], fill=top)
        for layer in range(3):
            base = 430 + layer * 110
            col = lerp(mid, ground, .45 + layer * .25)
            pts = [(0, H_)]
            x = 0
            while x <= W_:
                pts.append((x, base - rng.randint(0, 140 - layer * 30)))
                x += rng.randint(80, 200)
            pts += [(W_, base), (W_, H_)]
            d.polygon(pts, fill=col)
        if i in (3, 7, 2):
            d.rectangle([0, 620, W_, H_], fill=lerp(top, (30, 60, 90), .5))
            for k in range(30):
                y = rng.randint(630, 790)
                x = rng.randint(0, W_)
                d.line([(x, y), (x + rng.randint(30, 120), y)], fill=lerp(top, (255, 255, 255), .5), width=2)
        if i == 6:
            for _ in range(160):
                x, y = rng.randint(0, W_), rng.randint(0, 700)
                d.ellipse([x - 6, y - 4, x + 6, y + 4], fill=(255, 200, 215))
        if i == 5:
            for k in range(14):
                x = rng.randint(0, W_)
                d.line([(x, 0), (x + rng.randint(-30, 30), H_)], fill=(60, 120, 60), width=rng.randint(8, 20))
        im = im.filter(ImageFilter.GaussianBlur(1.2))
        fn = f"photo_{i + 1}.png"
        im.convert("RGB").save(SAMPLES / fn)
        names.append({"file": fn, "title": title})
    import json
    (SAMPLES / "photos.json").write_text(json.dumps(names, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    app_icon()
    app_icons()
    heat_samples()
    photos()
    print("art ok")
