#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""資料助秘VR研習學習中心 圖示：山景＋半山腰三層樓學習中心＋VR 頭戴裝置。
輸出 icon.png（256）、platform/icon.ico、platform/icon_*.png、docs/icon.png
用法：python -I tools/make_icon.py
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
S = 1024


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def make():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    # 背景：天空漸層
    bg = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(bg)
    for y in range(S):
        d.line([(0, y), (S, y)], fill=lerp((120, 200, 225), (240, 232, 205), y / S) + (255,))
    # 遠山、近山
    d.polygon([(0, 560), (180, 380), (330, 470), (520, 300), (720, 450), (880, 360), (1024, 470), (1024, 1024), (0, 1024)], fill=(110, 160, 150, 255))
    d.polygon([(0, 680), (220, 520), (430, 600), (640, 470), (860, 560), (1024, 520), (1024, 1024), (0, 1024)], fill=(52, 120, 92, 255))
    # 建築（三層）
    bx0, bx1 = 300, 760
    base = 700
    fh = 105
    for f in range(3):
        y1 = base - f * fh
        y0 = y1 - fh + 16
        d.rectangle([bx0, y0, bx1, y1], fill=(150, 210, 230, 255))
        for k in range(1, 6):
            x = bx0 + (bx1 - bx0) * k / 6
            d.line([(x, y0), (x, y1)], fill=(60, 80, 90, 255), width=6)
        d.rectangle([bx0 - 18, y1, bx1 + 18, y1 + 16], fill=(250, 250, 248, 255))
    d.rectangle([bx0 - 18, base - 3 * fh, bx1 + 18, base - 3 * fh + 18], fill=(250, 250, 248, 255))
    d.rectangle([bx0, base - 2 * fh - fh + 16, bx0 + 120, base], fill=(176, 122, 78, 255))   # 木作立面
    # VR 頭戴裝置（前景）
    g = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(g)
    gd.rounded_rectangle([170, 720, 854, 960], 110, fill=(30, 36, 42, 255))
    gd.rounded_rectangle([200, 748, 494, 932], 80, fill=(18, 120, 132, 255))
    gd.rounded_rectangle([530, 748, 824, 932], 80, fill=(18, 120, 132, 255))
    gd.ellipse([300, 800, 394, 880], fill=(150, 230, 235, 255))
    gd.ellipse([630, 800, 724, 880], fill=(150, 230, 235, 255))
    gd.polygon([(470, 960), (512, 900), (554, 960)], fill=(240, 232, 205, 0))
    shadow = g.filter(ImageFilter.GaussianBlur(14))
    sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sh.paste((0, 0, 0, 110), mask=shadow.split()[3])
    bg = Image.alpha_composite(bg, sh.transform((S, S), Image.AFFINE, (1, 0, 0, 0, 1, -12)))
    bg = Image.alpha_composite(bg, g)
    # 圓角裁切
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, S - 1, S - 1], 210, fill=255)
    img.paste(bg, (0, 0), mask)
    return img


if __name__ == "__main__":
    im = make()
    (ROOT / "platform").mkdir(exist_ok=True)
    (ROOT / "docs").mkdir(exist_ok=True)
    im.resize((256, 256), Image.LANCZOS).save(ROOT / "icon.png")
    im.resize((512, 512), Image.LANCZOS).save(ROOT / "docs" / "icon.png")
    for s in (16, 32, 48, 64, 128, 180, 192, 256, 512, 1024):
        im.resize((s, s), Image.LANCZOS).save(ROOT / "platform" / f"icon_{s}.png")
    im.save(ROOT / "platform" / "icon.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("icons ok")
