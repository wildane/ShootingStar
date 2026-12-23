#!/usr/bin/env python3
"""Jana helai animasi perlombongan AngkasaState (TD) untuk Shooting Star.

Cara guna (dari akar repo, perlu Python 3 + Pillow):
    python3 tools/jana_lombong.py

Output:
    assets/astronout/mining/td_sheet_atas.png
    (960x160, 6 frame 160x160, visor menghadap ATAS pada rotation 0;
     LombongVisual.gd memutarkan sprite ikut arah hadap pemain.)

Aset sumber (semua orientasi asal visor menghadap BAWAH, 4 frame mendatar
400x570 setiap satu di dalam kanvas 1600x570, kecuali badan yang juga
1600x570 supaya mudah diedit):
    assets/astronout/mining/src/gerudi.png        lapisan drill (bawah sekali)
    assets/astronout/mining/src/tangan_kanan.png  lapisan tangan kanan (atas drill)
    assets/astronout/mining/src/badan.png         badan float tanpa api jet (atas tangan)
    assets/astronout/mining/src/angin_asap.png    garisan angin + titik asap (atas semua)

Susunan lapisan (bawah ke atas): gerudi -> tangan_kanan -> badan -> angin_asap.

Cara tukar part:
  - Drill lain: ganti src/gerudi.png (4 frame 400x570, kedudukan sama).
  - Backpack / badan lain: ganti src/badan.png (tanpa api jet).
  - Tangan lain: ganti src/tangan_kanan.png.
  - Angin/asap lain: ganti src/angin_asap.png.
  Kemudian jalankan skrip ini semula dan uji tests/test_lombong_visual.tscn.

Tetapan penting:
  - SKALA = 0.037 / 0.15: saiz badan dalam sel 160 (SpriteLombong skala 0.15)
    sama dengan saiz SpriteAngkasa (skala 0.037).
  - Pusat merah (RAKC) digunakan untuk align badan supaya kekal berpusat.
  - 6 frame satu kitaran (1 s): frame sumber 0,1,2,3,2,1.
"""

from pathlib import Path
from PIL import Image

AKAR = Path(__file__).resolve().parent.parent
SRC = AKAR / "assets/astronout/mining/src"
OUT = AKAR / "assets/astronout/mining/td_sheet_atas.png"

W, H, FRAME = 400, 570, 160
SKALA = 0.037 / 0.15
SUSUNAN = ("gerudi.png", "tangan_kanan.png", "badan.png", "angin_asap.png")
PETA_FRAME = (0, 1, 2, 3, 2, 1)
# Pusat piksel merah (backpack) sasaran dalam sel 160x160 untuk arah atas.
SASARAN_MERAH = (79.55, 93.17)


def komposit(ke: int) -> Image.Image:
    kanvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for nama in SUSUNAN:
        lapisan = Image.open(SRC / nama).convert("RGBA")
        potong = lapisan.crop((ke * W, 0, (ke + 1) * W, H))
        kanvas = Image.alpha_composite(kanvas, potong)
    return kanvas


def pusat_merah(im: Image.Image) -> tuple[float, float]:
    p = im.load()
    xs, ys = [], []
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            r, g, b, a = p[x, y]
            if a > 200 and r > 180 and g < 110 and b < 110:
                xs.append(x)
                ys.append(y)
    return sum(xs) / len(xs), sum(ys) / len(ys)


def main() -> None:
    sumber = [komposit(i) for i in range(4)]
    helai = Image.new("RGBA", (FRAME * 6, FRAME), (0, 0, 0, 0))
    for j, idx in enumerate(PETA_FRAME):
        # Sumber visor bawah; helai akhir visor atas (rotation 0 = hadap atas).
        fr = sumber[idx].rotate(180, expand=True, resample=Image.BICUBIC)
        nw = int(round(W * SKALA))
        nh = int(round(H * SKALA))
        fr = fr.resize((nw, nh), Image.LANCZOS)
        cx, cy = pusat_merah(fr)
        ox = int(round(SASARAN_MERAH[0] - cx))
        oy = int(round(SASARAN_MERAH[1] - cy))
        sel = Image.new("RGBA", (FRAME, FRAME), (0, 0, 0, 0))
        sel.alpha_composite(fr, (ox, oy))
        helai.paste(sel, (j * FRAME, 0))
    helai.save(OUT)
    print("Siap:", OUT)


if __name__ == "__main__":
    main()
