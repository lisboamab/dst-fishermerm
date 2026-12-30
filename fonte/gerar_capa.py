"""Capa e ícone da Oficina, com recortes da arte original. Uso: gerar_capa.py [steamapps/common]"""
import runpy, zipfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R = Path(__file__).resolve().parent.parent
A = runpy.run_path(str(R / "fonte/importar_assets.py"), run_name="funcoes"); INK = (23, 18, 15)

def cena(texto):
    N = 512; im = Image.new("RGB", (N, N), (30, 48, 50)); luz = Image.new("L", (N, N)); ImageDraw.Draw(luz).ellipse([40, -10, 472, 420], fill=255)
    im.paste((143, 172, 150), (0, 0), luz.filter(ImageFilter.GaussianBlur(80))); im = im.convert("RGBA"); y = -52 if texto else 0
    lago = A["atlas"](A["DST"] / "anim/marsh_tile.zip").crop((742, 640, 1410, 1225)); im = A["colar"](im, A["reduzir"](lago, (470, 200)), 21, 292 + y)
    casa = A["atlas"](A["SW"] / "anim/merm_fisherman_house.zip").crop((0, 0, 230, 365)); im = A["colar"](im, A["reduzir"](casa, (252, 400)), 20, 44 + y)
    rosto = A["atlas"](A["SW"] / "anim/merm_fisherman_build.zip").crop((151, 131, 213, 206)); im = A["colar"](im, A["reduzir"](rosto, (186, 225)), 292, 190 + y)
    if texto:
        d = ImageDraw.Draw(im); F = "/mnt/c/Windows/Fonts/"
        for t, f, s, yy, e in (("Fishermerm", "georgiab.ttf", 54, 408, 7), ("to Together (Wurt)", "georgiab.ttf", 31, 451, 5), ("沃特的渔夫鱼人", "msyhbd.ttc", 28, 489, 5)):
            d.text((256, yy), t, font=ImageFont.truetype(F + f, s), anchor="mm", fill=(243, 234, 210), stroke_width=e, stroke_fill=INK)
    return im.convert("RGB")

cena(False).save(R / "workshop/icone.png"); p = cena(True)
for d in (R / "workshop", R / "fishermerm-to-together"): p.save(d / "preview.jpg", quality=90)
