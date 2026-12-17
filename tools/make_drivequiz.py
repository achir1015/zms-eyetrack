#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""交通部公路局「駕照筆試題庫」→ App 用的題庫 JSON＋標誌圖片。

來源（公路局官網 筆試題庫 https://www.thb.gov.tw/cl.aspx?n=12 公開下載）：
  機車駕照筆試題庫（804 題，115.02.18 版）
  汽車筆試題庫（115.06.09 公告，115.5.29 版）
依著作權法第 9 條，依法令舉行之考試試題不得為著作權之標的，可直接使用。
題庫更新時：改下面的網址再執行一次即可。

用法：python -I -X utf8 tools/make_drivequiz.py [PDF 暫存資料夾]
輸出：assets/drivequiz/moto.json、car.json、img/<m|c>_<題號>.png
"""
import json
import re
import sys
import urllib.request
from pathlib import Path

import pymupdf as fitz

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "drivequiz"
SRC = {
    "moto": ("https://ws.thb.gov.tw/001/Upload/436/relfile/12823/289760/64b54896-fe07-46b5-b75d-f9fb1de0135f.pdf",
             "機車駕照筆試題庫 115.02.18 版", "m"),
    "car": ("https://ws.thb.gov.tw/001/Upload/436/relfile/12823/300043/3e568308-71f7-433d-8489-5ca6fa448691.pdf",
            "汽車筆試題庫 115.06.09 公告", "c"),
}
FW = str.maketrans("（）１２３４０５６７８９", "()1234056789")
SKIP = re.compile(r"^答$|^圖\s*示$|題號|題目|題\s+目|━|^案$|^▎|駕照筆試題庫|筆試題庫\s*1|^第\s*\d+\s*頁|^—\s*\d+\s*—")


def cutout(pix, path):
    """外圍的白底去背（從四邊往內灌水），讓圓形、三角形標誌在 3D 路邊是真的形狀。"""
    from PIL import Image, ImageDraw
    im = Image.frombytes("RGB", (pix.width, pix.height), pix.samples).convert("RGBA")
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    stack = [(x, 0) for x in range(w)] + [(x, h - 1) for x in range(w)] + [(0, y) for y in range(h)] + [(w - 1, y) for y in range(h)]
    while stack:
        x, y = stack.pop()
        i = y * w + x
        if seen[i]:
            continue
        seen[i] = 1
        r, g, b, a = px[x, y]
        if r < 228 or g < 228 or b < 228:
            continue
        px[x, y] = (255, 255, 255, 0)
        if x > 0: stack.append((x - 1, y))
        if x < w - 1: stack.append((x + 1, y))
        if y > 0: stack.append((x, y - 1))
        if y < h - 1: stack.append((x, y + 1))
    im.save(str(path))


def lines_of(page):
    out = []
    for b in page.get_text("dict")["blocks"]:
        if b["type"] != 0:
            continue
        for ln in b["lines"]:
            t = "".join(s["text"] for s in ln["spans"]).strip()
            if not t:
                continue
            x0, y0, x1, y1 = ln["bbox"]
            if y0 < 50 or y0 > 785:
                continue
            size = max(s["size"] for s in ln["spans"])
            out.append({"x": x0, "y": (y0 + y1) / 2, "t": t, "size": size})
    out.sort(key=lambda l: (round(l["y"]), l["x"]))
    return out


def parse(pdf, kind, prefix):
    doc = fitz.open(pdf)
    img_dir = OUT / "img"
    img_dir.mkdir(parents=True, exist_ok=True)
    # 第一遍：所有題號（全域順序）
    anchors = []          # {p, y, n, a, text, img, cat}
    stream = []           # 文字行 {p, y, t, cat?}
    cat = ""
    for pi, page in enumerate(doc):
        ls = lines_of(page)
        pa = []
        merged = {}
        for l in ls:
            mm = re.match(r"^(\d+)\s+\(([1-4])\)\s*(.*)$", l["t"].translate(FW)) if l["x"] < 92 else None
            if l["x"] < (78 if kind == "moto" else 92) and (l["t"].isdigit() or mm):
                q = {"p": pi, "y": l["y"], "n": int(mm.group(1) if mm else l["t"]), "a": int(mm.group(2)) if mm else 0,
                     "text": "", "img": "", "cat": cat}
                anchors.append(q)
                pa.append(q)
                if mm and mm.group(3).strip():
                    merged[id(l)] = mm.group(3).strip()
        for l in ls:
            t = l["t"].translate(FW)
            if id(l) in merged:
                stream.append({"p": pi, "y": l["y"], "t": merged[id(l)]})
                continue
            if l["x"] < 92 and re.match(r"^\d+\s+\([1-4]\)\s*$", t):
                continue
            if (l["x"] < (78 if kind == "moto" else 92) and l["t"].isdigit()) or SKIP.search(t):
                continue
            if l["x"] < 70 and not re.match(r"^\d", t):   # 分類標題
                c = re.sub(r"^(架構[一二三四五六]|分類)\s*", "", t).strip()
                if c and "索引" not in c:
                    stream.append({"p": pi, "y": l["y"], "cat": c})
                continue
            if l["size"] > 13.5:          # 頁中大標題（架構名稱）
                continue
            m = None
            if kind == "moto" and 80 <= l["x"] < 98:
                m = re.match(r"^([1-4])(?:\s+(.*))?$", t)
            elif kind == "car" and 92 <= l["x"] < 116:
                m = re.match(r"^\(([1-4])\)\s*(.*)$", t)
            if m:
                near = min(pa, key=lambda q: abs(q["y"] - l["y"])) if pa else None
                if near and abs(near["y"] - l["y"]) < 12:
                    near["a"] = int(m.group(1))
                t = (m.group(2) or "").strip()
                if not t:
                    continue
            stream.append({"p": pi, "y": l["y"], "t": t})
        # 圖片：配給同頁 y 最近的題號（先記下位置，最後再裁切）
        for info in page.get_image_info(xrefs=True):
            x0, y0, x1, y1 = info["bbox"]
            if not pa or x1 - x0 < 15:
                continue
            cy = (y0 + y1) / 2
            q = min(pa, key=lambda q: abs(q["y"] - cy))
            if abs(q["y"] - cy) > 60:
                continue
            q.setdefault("rects", []).append(fitz.Rect(x0, y0, x1, y1))
    # 第二遍：依序把文字行分給題目
    k = -1
    cur_cat = ""
    for l in stream:
        if "cat" in l:
            cur_cat = l["cat"]
            continue
        def dist(i):
            if i < 0 or i >= len(anchors):
                return 1e9
            return abs((anchors[i]["p"] * 842 + anchors[i]["y"]) - (l["p"] * 842 + l["y"]))
        if k < 0:
            if dist(0) > 60:
                continue
            k = 0
            anchors[0]["cat"] = cur_cat
        elif "(3)" in anchors[k]["text"] and k + 1 < len(anchors) and (dist(k + 1) < dist(k) or
                (re.search(r"[。？?！]\s*$", anchors[k]["text"]) and dist(k + 1) < dist(k) + 40)):
            k += 1
            anchors[k]["cat"] = cur_cat
        anchors[k]["text"] += l["t"]
    # 拆選項
    out = []
    bad = []
    for q in anchors:
        s = re.sub(r"\s+", " ", q["text"]).replace(" (", "(")
        parts = re.split(r"\(([1-4])\)", s)
        stem = parts[0].strip(" ：:")
        opts = {}
        for i in range(1, len(parts) - 1, 2):
            opts.setdefault(int(parts[i]), parts[i + 1].strip(" 。;；").strip())
        if not (1 in opts and 2 in opts and 3 in opts) or q["a"] not in opts:
            if q.get("rects") and q["a"]:
                opts = {1: "", 2: "", 3: ""}
            else:
                bad.append(q["n"])
                continue
        stem = re.sub(r"^[^，。？]{0,3}。\s*", "", stem)
        o3 = opts[3] if 3 in opts else ""
        tail = re.match(r"^(.+?)。\s*(\S.{0,24})$", o3)
        if tail and not re.match(r"^[但如且並及或]", tail.group(2)) and stem:
            opts[3] = tail.group(1)
            stem = stem + "＿＿" + tail.group(2).rstrip("。")
        rects = q.get("rects", [])
        if rects:
            pic_opts = all(not opts[k2] for k2 in (1, 2, 3))
            if pic_opts:
                r = fitz.Rect(rects[0])
                for rr in rects[1:]:
                    if abs(rr.y0 - rects[0].y0) < 20:
                        r |= rr
                r.y1 += 3
                r.x0 -= 28
                r.x1 += 4
                for k2 in (1, 2, 3):
                    opts[k2] = "第 %d 個" % k2
            else:
                r = max(rects, key=lambda x: x.width * x.height)
            q["img"] = f"{prefix}_{q['n']}.png"
            pix = doc[q["p"]].get_pixmap(clip=r, dpi=200)
            if pic_opts:
                pix.save(str(img_dir / q["img"]))      # 三選一圖片題保留白底（含編號）
            else:
                cutout(pix, img_dir / q["img"])
        if not stem:
            stem = "這個標誌（標線、號誌）的意思是？" if q["img"] else ""
        out.append({"n": q["n"], "cat": q["cat"], "q": stem, "o": [opts[k2] for k2 in sorted(opts)], "a": q["a"], "img": q["img"]})
    return out, bad


def main():
    tmp = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT.parent / "build" / "thb"
    tmp.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    meta = {}
    for kind, (url, ver, prefix) in SRC.items():
        pdf = tmp / f"{kind}.pdf"
        if not pdf.exists():
            urllib.request.urlretrieve(url, pdf)
        qs, bad = parse(pdf, kind, prefix)
        (OUT / f"{kind}.json").write_text(json.dumps({"version": ver, "source": url, "questions": qs}, ensure_ascii=False, indent=0), encoding="utf-8")
        print(kind, "題數", len(qs), "略過", len(bad), bad[:30], "有圖", sum(1 for q in qs if q["img"]))


if __name__ == "__main__":
    main()
