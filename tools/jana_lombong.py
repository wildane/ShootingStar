#!/usr/bin/env python3
"""Jana helai animasi perlombongan AngkasaState (TD) untuk Shooting Star.

Cara guna (dari akar repo, perlu Python 3 + Pillow):
    python3 tools/jana_lombong.py

Output:
    assets/astronout/mining/td_sheet_atas.png
    (960x192, 6 frame 160x192, visor menghadap ATAS pada rotation 0;
     LombongVisual.gd memutarkan sprite ikut arah hadap pemain.)

Aset sumber (semua orientasi asal visor menghadap BAWAH, 4 frame mendatar
400x570 setiap satu di dalam kanvas 1600x570):
    assets/astronout/mining/src/gerudi.png        lapisan drill (bawah sekali)
    assets/astronout/mining/src/tangan_kanan.png  lapisan tangan kanan (atas drill)
    assets/astronout/mining/src/badan.png         badan float tanpa api jet (atas tangan)
    assets/astronout/mining/src/angin_asap.png    garisan angin + titik asap (atas semua)

Susunan lapisan (bawah ke atas): gerudi -> tangan_kanan -> badan -> angin_asap.

Saiz drill: SKALA_GERUDI membesarkan lapisan drill SAHAJA, berpaut pada titik
genggaman tangan (PIVOT_GERUDI + getaran frame), jadi nisbah, arah mata drill
dan genggaman tangan kekal. Badan, tangan dan angin tidak diskalakan.

Cara tukar part:
  - Drill lain: ganti src/gerudi.png (4 frame 400x570, kedudukan sama).
  - Backpack / badan lain: ganti src/badan.png (tanpa api jet).
  - Tangan lain: ganti src/tangan_kanan.png.
  - Angin/asap lain: ganti src/angin_asap.png.
  Kemudian jalankan skrip ini semula dan uji tests/test_lombong_visual.tscn.

Tetapan penting:
  - SKALA = 0.037 / 0.15: saiz badan dalam sel 160 (SpriteLombong skala 0.15)
    sama dengan saiz SpriteAngkasa (skala 0.037).
  - Pusat merah (SASARAN_MERAH) digunakan untuk align badan supaya kekal berpusat.
  - 6 frame satu kitaran (1 s): frame sumber 0,1,2,3,2,1.
"""

from pathlib import Path
from PIL import Image

AKAR = Path(__file__).resolve().parent.parent
SRC = AKAR / "assets/astronout/mining/src"
OUT = AKAR / "assets/astronout/mining/td_sheet_atas.png"

W, H, FRAME = 400, 570, 160
# Sel akhir 160 x 192: ruang atas tambahan untuk drill besar tanpa ubah
# kedudukan badan (badan kekal pada jarak sama dari pusat sel).
FRAME_TINGGI = 192
SKALA = 0.037 / 0.15
SUSUNAN = ("gerudi.png", "tangan_kanan.png", "badan.png", "angin_asap.png")
PETA_FRAME = (0, 1, 2, 3, 2, 1)
# Pusat piksel merah (backpack) sasaran dalam sel untuk arah atas.
# Nilai asal sel 160x160 ialah (79.55, 93.17); dengan sel 192 tinggi,
# y ditambah (192-160)/2 = 16 supaya badan kekal berpusat sama.
SASARAN_MERAH = (79.55, 93.17 + (FRAME_TINGGI - FRAME) / 2.0)

# Getaran tangan + drill dalam kanvas sumber 400x570 (frame 0..3).
GETARAN = ((0, 0), (6, -5), (-6, 4), (4, 5))
# Titik genggaman tangan pada kanvas sumber (frame 0, visor bawah).
PIVOT_GERUDI = (46.0, 424.0)
# Faktor pembesaran drill sahaja (1.0 = saiz asal).
SKALA_GERUDI = 1.45
# Kanvas kerja sumber dibesarkan supaya hujung drill tidak terpotong.
H_KANVAS = 646


def _tampal_potong(dst: Image.Image, src: Image.Image, ox: int, oy: int) -> None:
    """Tampal src pada (ox, oy) dst; bahagian negatif dipotong."""
    sx = max(0, -ox)
    sy = max(0, -oy)
    potong = src.crop((sx, sy, src.width, src.height))
    dst.alpha_composite(potong, (max(ox, 0), max(oy, 0)))


def _skala_sekitar(im: Image.Image, px: float, py: float, f: float) -> Image.Image:
    """Skalakan im tentang titik (px, py); hasil pada kanvas W x H_KANVAS."""
    nw = int(round(im.width * f))
    nh = int(round(im.height * f))
    besar = im.resize((nw, nh), Image.LANCZOS)
    ox = int(round(px - px * f))
    oy = int(round(py - py * f))
    keluar = Image.new("RGBA", (W, H_KANVAS), (0, 0, 0, 0))
    _tampal_potong(keluar, besar, ox, oy)
    return keluar


def _kanvas_lapisan(nama: str) -> list[Image.Image]:
    lapisan = Image.open(SRC / nama).convert("RGBA")
    hasil = []
    for i in range(4):
        potong = lapisan.crop((i * W, 0, (i + 1) * W, H))
        if nama == "gerudi.png" and SKALA_GERUDI != 1.0:
            gx, gy = GETARAN[i]
            hasil.append(
                _skala_sekitar(
                    potong,
                    PIVOT_GERUDI[0] + gx,
                    PIVOT_GERUDI[1] + gy,
                    SKALA_GERUDI,
                )
            )
        else:
            sel = Image.new("RGBA", (W, H_KANVAS), (0, 0, 0, 0))
            sel.alpha_composite(potong, (0, 0))
            hasil.append(sel)
    return hasil


def komposit(ke: int, lapisan: dict[str, list[Image.Image]]) -> Image.Image:
    kanvas = Image.new("RGBA", (W, H_KANVAS), (0, 0, 0, 0))
    for nama in SUSUNAN:
        kanvas = Image.alpha_composite(kanvas, lapisan[nama][ke])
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
    lapisan = {nama: _kanvas_lapisan(nama) for nama in SUSUNAN}
    sumber = [komposit(i, lapisan) for i in range(4)]
    helai = Image.new("RGBA", (FRAME * 6, FRAME_TINGGI), (0, 0, 0, 0))
    for j, idx in enumerate(PETA_FRAME):
        # Sumber visor bawah; helai akhir visor atas (rotation 0 = hadap atas).
        fr = sumber[idx].rotate(180, expand=True, resample=Image.BICUBIC)
        nw = int(round(fr.width * SKALA))
        nh = int(round(fr.height * SKALA))
        fr = fr.resize((nw, nh), Image.LANCZOS)
        cx, cy = pusat_merah(fr)
        ox = int(round(SASARAN_MERAH[0] - cx))
        oy = int(round(SASARAN_MERAH[1] - cy))
        sel = Image.new("RGBA", (FRAME, FRAME_TINGGI), (0, 0, 0, 0))
        _tampal_potong(sel, fr, ox, oy)
        helai.paste(sel, (j * FRAME, 0))
    helai.save(OUT)
    print("Siap:", OUT)


if __name__ == "__main__":
    main()
