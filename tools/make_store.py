#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Meta Horizon 商店素材：封面（橫 2560×1440、方 1440、直 1008×1440）、Hero 3000×900、圖示 512（直角實心）、5 張截圖。
截圖先用 Godot 拍（--shot-hd，2560×1440，不含電腦版狀態列）放在 SHOTS 資料夾：
  s1_home.png s2_snake.png s3_heat.png s4_calib.png s5_keyboard.png
用法：python -I tools/make_store.py <截圖資料夾>
輸出：../build/store/meta/
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT.parent / "build" / "store" / "meta"
FONT = str(ROOT / "assets" / "fonts" / "NotoSansTC.ttf")
TOP = (26, 150, 158)
BOT = (14, 70, 92)


def grad(w, h, a=TOP, b=BOT):
    im = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / max(1, h - 1)
        d.line([(0, y), (w, y)], fill=tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)))
    return im


def font(size, bold=True):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_name("Bold" if bold else "Regular")
    except Exception:
        pass
    return f


def icon(size):
    """直角實心圖示：把圓角圖示貼在同色漸層上。"""
    bg = grad(size, size)
    ic = Image.open(ROOT / "platform" / "icon_1024.png").convert("RGBA").resize((size, size), Image.LANCZOS)
    bg.paste(ic, (0, 0), ic)
    return bg


def cover(w, h, home: Image.Image):
    """封面：主畫面截圖（模糊、壓暗）＋大圖示＋標題。"""
    sc = max(w / home.width, h / home.height)
    bg = home.resize((int(home.width * sc), int(home.height * sc)), Image.LANCZOS)
    x0 = (bg.width - w) // 2
    y0 = (bg.height - h) // 2
    bg = bg.crop((x0, y0, x0 + w, y0 + h)).filter(ImageFilter.GaussianBlur(max(w, h) / 260))
    ov = grad(w, h, (10, 90, 100), (6, 30, 46)).convert("RGBA")
    ov.putalpha(205)
    bg = bg.convert("RGBA")
    bg.alpha_composite(ov)
    d = ImageDraw.Draw(bg)
    short = min(w, h)
    isz = int(short * (0.36 if w >= h else 0.42))
    ic = Image.open(ROOT / "platform" / "icon_1024.png").convert("RGBA").resize((isz, isz), Image.LANCZOS)
    sh = Image.new("RGBA", (isz + 80, isz + 80), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle([40, 52, isz + 40, isz + 52], radius=isz // 5, fill=(0, 0, 0, 120))
    sh = sh.filter(ImageFilter.GaussianBlur(22))
    title = "眼動追蹤"
    sub = "看著就選取・捏一下就點選"
    en = "Eye Tracking"
    if w / h > 1.4:   # 橫式：左圖右字
        tsz = int(h * 0.15)
        tw = d.textlength(title, font=font(tsz))
        total = isz + int(w * 0.04) + max(tw, d.textlength(sub, font=font(int(tsz * 0.34), False)))
        ix = int((w - total) / 2)
        iy = (h - isz) // 2
        bg.alpha_composite(sh, (ix - 40, iy - 40))
        bg.alpha_composite(ic, (ix, iy))
        tx = ix + isz + int(w * 0.04)
        d.text((tx, h * 0.5 - tsz * 0.95), title, font=font(tsz), fill=(255, 255, 255))
        d.text((tx + 4, h * 0.5 + tsz * 0.28), en, font=font(int(tsz * 0.38)), fill=(170, 235, 238))
        d.text((tx + 4, h * 0.5 + tsz * 0.82), sub, font=font(int(tsz * 0.3), False), fill=(232, 244, 246))
    else:             # 方、直式：上圖下字
        tsz = int(w * (0.15 if w == h else 0.17))
        ix = (w - isz) // 2
        iy = int(h * (0.16 if w == h else 0.2))
        bg.alpha_composite(sh, (ix - 40, iy - 40))
        bg.alpha_composite(ic, (ix, iy))
        y = iy + isz + int(h * 0.05)
        for txt, f, col, gap in ((title, font(tsz), (255, 255, 255), 1.25),
                                 (en, font(int(tsz * 0.4)), (170, 235, 238), 0.75),
                                 (sub, font(int(tsz * 0.3), False), (232, 244, 246), 0)):
            d.text(((w - d.textlength(txt, font=f)) / 2, y), txt, font=f, fill=col)
            y += int(tsz * gap)
    return bg.convert("RGB")


def main():
    shots = Path(sys.argv[1]) if len(sys.argv) > 1 else OUT / "shots"
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "screenshots").mkdir(exist_ok=True)
    home = Image.open(shots / "s1_home.png").convert("RGB")
    cover(2560, 1440, home).save(OUT / "Cover_Landscape_2560x1440.png")
    cover(1440, 1440, home).save(OUT / "Cover_Square_1440x1440.png")
    cover(1008, 1440, home).save(OUT / "Cover_Portrait_1008x1440.png")
    cover(3000, 900, home).save(OUT / "Hero_3000x900.png")
    icon(512).save(OUT / "Icon_512x512.png")
    for i, n in enumerate(["s1_home", "s2_snake", "s3_heat", "s4_calib", "s5_keyboard"], 1):
        Image.open(shots / f"{n}.png").convert("RGB").resize((2560, 1440), Image.LANCZOS).save(OUT / "screenshots" / f"{i}_{n[3:]}_2560x1440.png")
    for p in sorted(OUT.rglob("*.png")):
        im = Image.open(p)
        print(p.relative_to(OUT), im.size, im.mode)


if __name__ == "__main__":
    main()
