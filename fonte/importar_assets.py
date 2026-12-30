"""Copia a arte e o som originais do Fishermerm da SUA instalação de Shipwrecked para o mod.
Uso: importar_assets.py [pasta steamapps/common]   (requer Pillow)"""
import io, shutil, struct, sys, zipfile
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw

COMMON = Path(sys.argv[1] if len(sys.argv) > 1 else "/mnt/c/Program Files (x86)/Steam/steamapps/common")
SW = COMMON / "dont_starve/data/DLC0002"
DST = COMMON / "Don't Starve Together/data"
MOD = Path(__file__).resolve().parent.parent / "fishermerm-to-together"

def ler_tex(b):
    s, = struct.unpack_from("<I", b, 4); comp = (s >> 4) & 31; n = (s >> 13) & 31
    w, h, _, tam = struct.unpack_from("<HHHI", b, 8); d = b[8 + 10 * n:][:tam]
    if comp > 2: im = Image.frombytes("RGBA", (w, h), d)
    else:
        dds = b"DDS " + struct.pack("<7I", 124, 0x81007, h, w, tam, 0, 1) + bytes(44) + struct.pack("<2I4s5I", 32, 4, (b"DXT1", b"DXT3", b"DXT5")[comp], 0, 0, 0, 0, 0) + struct.pack("<5I", 0x1000, 0, 0, 0, 0)
        im = Image.open(io.BytesIO(dds + d)).convert("RGBA")
    return im.transpose(Image.FLIP_TOP_BOTTOM)

def reduzir(im, tam):
    """A arte da Klei já vem com alfa pré-multiplicado: cada canal é reduzido sozinho.
    Em RGBA o Pillow multiplicaria de novo e serrilharia as bordas."""
    r, g, b, a = (c.resize(tam, Image.LANCZOS) for c in im.split())
    return Image.merge("RGBA", [ImageChops.darker(c, a) for c in (r, g, b)] + [a])

def cor_do_bloco(px):
    """Melhor par de cores DXT para 16 pixels, testando todos os pares (o do Pillow deixa blocos visíveis)."""
    q = lambda c: (c[0] * 31 + 127) // 255 << 11 | (c[1] * 63 + 127) // 255 << 5 | (c[2] * 31 + 127) // 255
    d = lambda v: ((v >> 11) * 255 // 31, (v >> 5 & 63) * 255 // 63, (v & 31) * 255 // 31)
    cores = sorted({q(p) for p in px}, reverse=True); melhor = None
    for i, a in enumerate(cores):
        for b in cores[i + 1:] or [0]:
            A, B = d(a), d(b)
            pal = (A, B, tuple((2 * x + y) // 3 for x, y in zip(A, B)), tuple((x + 2 * y) // 3 for x, y in zip(A, B)))
            erro = bits = 0
            for n, p in enumerate(px):
                e, k = min((sum((x - y) ** 2 for x, y in zip(p, c)), k) for k, c in enumerate(pal))
                erro += e; bits |= k << 2 * n
            if melhor is None or erro < melhor[0]: melhor = (erro, a, b, bits)
    return struct.pack("<HHI", *melhor[1:])

def dxt5(im):
    b = io.BytesIO(); im.save(b, "DDS", pixel_format="DXT5"); d = bytearray(b.getvalue()[128:])
    px = im.convert("RGB").load(); n = 0
    for y in range(0, im.height, 4):
        for x in range(0, im.width, 4):
            d[n + 8:n + 16] = cor_do_bloco([px[x + i, y + j] for j in range(4) for i in range(4)]); n += 16
    return bytes(d)

def gravar_tex(im, destino):
    """Grava .tex (DXT5, com mips) e .xml com um único elemento do mesmo nome."""
    lado = im.width; base = im.transpose(Image.FLIP_TOP_BOTTOM); mips = []; n = lado
    while n:
        mips.append((n, dxt5(reduzir(base, (max(n, 4),) * 2)))); n //= 2
    with open(destino.with_suffix(".tex"), "wb") as f:
        f.write(b"KTEX" + struct.pack("<I", 0xFFF00000 | (len(mips) << 13) | 0x220))
        for n, x in mips: f.write(struct.pack("<HHHI", n, n, 0, len(x)))
        for _, x in mips: f.write(x)
    e = .5 / lado; nome = destino.name + ".tex"
    destino.with_suffix(".xml").write_text(f'<Atlas><Texture filename="{nome}" /><Elements><Element name="{nome}" u1="{e}" u2="{1-e}" v1="{e}" v2="{1-e}" /></Elements></Atlas>\n')

def enquadrar(im, lado, margem=2):
    im = im.crop(im.getchannel("A").point(lambda a: 255 if a > 20 else 0).getbbox()); util = lado - 2 * margem
    k = util / max(im.size); im = reduzir(im, (max(1, round(im.width * k)), max(1, round(im.height * k))))
    o = Image.new("RGBA", (lado, lado)); o.paste(im, ((lado - im.width) // 2, (lado - im.height) // 2)); return o

def colar(fundo, im, x, y):
    """Sobrepõe im ao fundo; os dois com alfa pré-multiplicado."""
    cam = Image.new("RGBA", fundo.size); cam.paste(im, (x, y)); inv = ImageChops.invert(cam.getchannel("A"))
    return Image.merge("RGBA", [ImageChops.add(c, ImageChops.multiply(f, inv)) for c, f in zip(cam.split(), fundo.split())])

def icone_da_casa(casa, rosto):
    """Como o ícone da casa de merm do DST: a cabeça do morador sob o telhado da casa dele."""
    # Só telhado e tridentes, sem a parede e a placa de peixe.
    contorno = [(0, 0), (239, 0), (239, 160), (190, 151), (188, 132), (180, 117), (170, 107), (153, 101), (133, 90), (117, 83), (100, 83), (73, 97), (60, 108), (42, 127), (42, 151), (23, 154), (0, 160)]
    mascara = Image.new("L", casa.size); ImageDraw.Draw(mascara).polygon(contorno, fill=255)
    telhado = Image.merge("RGBA", [ImageChops.multiply(c, mascara) for c in casa.split()])
    telhado = telhado.crop(telhado.getbbox()); rosto = rosto.crop(rosto.getbbox())
    telhado = reduzir(telhado, (62, round(62 * telhado.height / telhado.width)))
    rosto = reduzir(rosto, (32, round(32 * rosto.height / rosto.width)))
    icone = colar(Image.new("RGBA", (64, 64)), telhado, 1, 0)
    return colar(icone, rosto, 16, 64 - rosto.height)

def atlas(zipado): return ler_tex(zipfile.ZipFile(zipado).read("atlas-0.tex"))

def importar():
    for p in ("anim", "sound", "images"): (MOD / p).mkdir(exist_ok=True)
    for f in ("merm_fisherman_build", "merm_fisherman_house", "merm_fishing"): shutil.copyfile(SW / f"anim/{f}.zip", MOD / f"anim/{f}.zip")
    for f in ("dontstarve_DLC002.fev", "dontstarve_shipwreckedSFX.fsb"): shutil.copyfile(SW / f"sound/{f}", MOD / f"sound/{f}")

    casa = atlas(SW / "anim/merm_fisherman_house.zip").crop((0, 0, 230, 365))
    gravar_tex(enquadrar(casa, 64), MOD / "images/mermhouse_fisher_map")
    rosto = atlas(SW / "anim/merm_fisherman_build.zip").crop((151, 131, 213, 206))
    gravar_tex(enquadrar(rosto, 128, 6), MOD / "modicon")
    gravar_tex(icone_da_casa(casa, rosto), MOD / "images/mermhouse_fisher")
    lago = atlas(DST / "anim/marsh_tile.zip").crop((742, 640, 1410, 1225))
    gravar_tex(enquadrar(lago, 64), MOD / "images/mermfisher_pond")

if __name__ == "__main__": importar()
