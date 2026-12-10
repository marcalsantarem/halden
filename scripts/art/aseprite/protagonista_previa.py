"""Prévia do protagonista sem o Aseprite.

Lê o bloco de dados (entre "-- BEGIN DATA" e "-- END DATA") de protagonista.lua,
monta os quadros exatamente como o script Lua (mesmas camadas, vistas, partes,
trocas por quadro e deslocamentos) e grava, para cada tamanho:
  - folha_<tam>.png: todos os quadros lado a lado, ampliados (×6 por padrão);
  - <anim>_<tam>.gif: animação ampliada;
  - direcoes_<tam>.png e direcoes_<idle|walk>_<tam>.gif: frente, costas e perfil
    lado a lado (quando o Lua tiver as tags *_down, *_up e *_side);
e também comparacao.png (referência reduzida ao lado do primeiro quadro de cada
vista; a referência é a folha do dono com frente, costas e perfil).

Uso: python3 -I protagonista_previa.py <protagonista.lua> <pasta_saida> [referencia.png]
"""
import os
import re
import sys

from PIL import Image

SCALE = 6
BG = (58, 60, 64, 255)  # fundo neutro escuro das prévias


# ---------------------------------------------------------------- leitor Lua mínimo
TOKEN = re.compile(r'\s+|--[^\n]*|"((?:[^"\\]|\\.)*)"|(-?\d+(?:\.\d+)?)|([A-Za-z_]\w*)|(.)')


def tokenize(src):
    out = []
    for m in TOKEN.finditer(src):
        s, num, ident, sym = m.groups()
        if s is not None:
            out.append(("str", s))
        elif num is not None:
            out.append(("num", float(num) if "." in num else int(num)))
        elif ident is not None:
            out.append(("id", ident))
        elif sym is not None:
            out.append(("sym", sym))
    return out


class Parser:
    def __init__(self, toks):
        self.t, self.i = toks, 0

    def peek(self, k=0):
        return self.t[self.i + k] if self.i + k < len(self.t) else (None, None)

    def take(self, kind=None, val=None):
        tok = self.peek()
        if (kind and tok[0] != kind) or (val is not None and tok[1] != val):
            raise SyntaxError("esperado %s %s, veio %s" % (kind, val, tok))
        self.i += 1
        return tok

    def value(self):
        kind, v = self.peek()
        if kind in ("str", "num"):
            self.i += 1
            return v
        if kind == "id" and v in ("true", "false", "nil"):
            self.i += 1
            return {"true": True, "false": False, "nil": None}[v]
        if kind == "sym" and v == "{":
            return self.table()
        raise SyntaxError("valor inesperado: %s" % (self.peek(),))

    def table(self):
        self.take("sym", "{")
        arr, dic = [], {}
        while self.peek() != ("sym", "}"):
            if self.peek() == ("sym", "["):
                self.take()
                key = self.value()
                self.take("sym", "]")
                self.take("sym", "=")
                dic[key] = self.value()
            elif self.peek()[0] == "id" and self.peek(1) == ("sym", "="):
                key = self.take()[1]
                self.take("sym", "=")
                dic[key] = self.value()
            else:
                arr.append(self.value())
            if self.peek()[0] == "sym" and self.peek()[1] in (",", ";"):
                self.take()
        self.take("sym", "}")
        if dic and arr:
            raise SyntaxError("tabela mista não suportada")
        return dic if dic or not arr else arr

    def statements(self):
        env = {}
        while self.peek()[0] is not None:
            self.take("id", "local")
            name = self.take("id")[1]
            self.take("sym", "=")
            env[name] = self.value()
        return env


def load_data(lua_path):
    src = open(lua_path, encoding="utf-8").read()
    a = src.index("-- BEGIN DATA")
    b = src.index("-- END DATA")
    return Parser(tokenize(src[a:b])).statements()


# ---------------------------------------------------------------- montagem dos quadros
def palette_rgba(data):
    pal = []
    for i, h in enumerate(data["PALETTE"]):
        pal.append((int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 0 if i == 0 else 255))
    return pal


def draw_part(canvas, base, keys, part, dx, dy):
    w, h = base["w"], base["h"]
    for y, row in enumerate(base[part]):
        if len(row) != w:
            raise ValueError("%s: linha %d com %d px (esperado %d)" % (part, y + 1, len(row), w))
        for x, ch in enumerate(row):
            idx = keys.index(ch)  # ValueError se a letra não existir
            if idx and 0 <= x + dx < w and 0 <= y + dy < h:
                canvas[y + dy][x + dx] = idx
    if len(base[part]) != h:
        raise ValueError("%s: %d linhas (esperado %d)" % (part, len(base[part]), h))


def part_for(data, base, anim, frame, slot):
    """Mesma regra de partFor no Lua: troca do quadro, versão da vista ou a da frente."""
    use = frame.get("use") or {}
    if slot in use:
        return use[slot]
    prefix = data.get("VIEWS", {}).get(anim.get("view", "down"), "")
    return prefix + slot if prefix + slot in base else slot


def render_frames(data, size):
    base = data["BASES"][size]
    keys, pal = data["KEYS"], palette_rgba(data)
    frames = []
    for anim in data["ANIMS"]:
        scale = base["amp"] if anim["amp"] else 1
        imgs = []
        for frame in anim["frames"]:
            frame = frame if isinstance(frame, dict) else {}
            out = Image.new("RGBA", (base["w"], base["h"]), (0, 0, 0, 0))
            for layer in data["LAYERS"]:
                canvas = [[0] * base["w"] for _ in range(base["h"])]
                for slot in layer["parts"]:
                    dx, dy = frame.get(slot, [0, 0])
                    part = part_for(data, base, anim, frame, slot)
                    draw_part(canvas, base, keys, part, dx * scale, dy * scale)
                lim = Image.new("RGBA", (base["w"], base["h"]), (0, 0, 0, 0))
                lim.putdata([pal[v] if v else (0, 0, 0, 0) for row in canvas for v in row])
                if layer["opacity"] < 255:
                    a = lim.getchannel("A").point(lambda v, o=layer["opacity"]: v * o // 255)
                    lim.putalpha(a)
                out = Image.alpha_composite(out, lim)
            imgs.append(out)
        frames.append((anim["name"], anim["ms"], imgs))
    return frames


def on_bg(img, scale=SCALE):
    bg = Image.new("RGBA", img.size, BG)
    return Image.alpha_composite(bg, img).resize(
        (img.width * scale, img.height * scale), Image.Resampling.NEAREST)


VIEW_ORDER = ("down", "up", "side")
GAP = 20


def row(imgs, gap=GAP):
    out = Image.new("RGB", (sum(i.width for i in imgs) + gap * (len(imgs) - 1),
                            max(i.height for i in imgs)), BG[:3])
    x = 0
    for i in imgs:
        out.paste(i.convert("RGB"), (x, out.height - i.height))
        x += i.width + gap
    return out


def directions(anims, out_dir, size):
    """Frente, costas e perfil lado a lado: PNG do 1º quadro e GIF de idle e walk."""
    by_name = dict((n, (ms, imgs)) for n, ms, imgs in anims)
    for kind in ("idle", "walk"):
        names = ["%s_%s" % (kind, v) for v in VIEW_ORDER]
        if not all(n in by_name for n in names):
            return []
        ms, _ = by_name[names[0]]
        count = len(by_name[names[0]][1])
        big = [row([on_bg(by_name[n][1][i]) for n in names]) for i in range(count)]
        big = [b.convert("P", palette=Image.Palette.ADAPTIVE) for b in big]
        big[0].save(os.path.join(out_dir, "direcoes_%s_%s.gif" % (kind, size)), save_all=True,
                    append_images=big[1:], duration=ms, loop=0, disposal=2)
    firsts = [on_bg(by_name["idle_%s" % v][1][0]) for v in VIEW_ORDER]
    row(firsts).save(os.path.join(out_dir, "direcoes_%s.png" % size))
    return firsts


def main(lua_path, out_dir, ref_path=None):
    os.makedirs(out_dir, exist_ok=True)
    data = load_data(lua_path)
    sizes = list(data["BASES"].keys())
    firsts = []
    for size in sizes:
        anims = render_frames(data, size)
        all_frames = [f for _, _, imgs in anims for f in imgs]
        w, h = all_frames[0].size
        sheet = Image.new("RGBA", (w * len(all_frames), h), (0, 0, 0, 0))
        for i, f in enumerate(all_frames):
            sheet.paste(f, (i * w, 0))
        on_bg(sheet).save(os.path.join(out_dir, "folha_%s.png" % size))
        for name, ms, imgs in anims:
            big = [on_bg(f).convert("P", palette=Image.Palette.ADAPTIVE) for f in imgs]
            big[0].save(os.path.join(out_dir, "%s_%s.gif" % (name, size)), save_all=True,
                        append_images=big[1:], duration=ms, loop=0, disposal=2)
        firsts += directions(anims, out_dir, size) or [on_bg(all_frames[0])]
    # comparação: referência reduzida (frente, costas, perfil) + primeiro quadro de cada vista
    parts = []
    if ref_path:
        ref = Image.open(ref_path).convert("RGB")
        box = ref.crop((0, 250, ref.width, 1840))
        th = max(f.height for f in firsts)
        parts.append(box.resize((round(box.width * th / box.height), th), Image.Resampling.LANCZOS))
    row(parts + firsts).save(os.path.join(out_dir, "comparacao.png"))
    print("ok:", ", ".join(sizes), "->", out_dir)


if __name__ == "__main__":
    main(*sys.argv[1:4])
