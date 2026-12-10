"""Folha do infectado comum para a Godot, no formato da exportação do Aseprite.

Lê os dados de infectado_comum.lua (mesmo leitor de protagonista_previa.py, que precisa
estar na mesma pasta) e grava, em escala 1 e sem fundo:
  - infectado_comum_32x48.png: faixa horizontal com todos os quadros, PNG indexado
    (índice 0 transparente), como o Aseprite exporta um sprite indexado;
  - infectado_comum_32x48.json: formato "json-array" do Aseprite (frames com "duration"
    em ms de cada quadro e meta.frameTags com as tags).

As camadas são achatadas na ordem de LAYERS, sem a opacidade da camada (a sombra sai na
cor da paleta), igual à exportação indexada do protagonista feita pelo dono.

Uso: python3 -I infectado_folha.py <infectado_comum.lua> <pasta_saida>
"""
import json
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from PIL import Image  # noqa: E402

from protagonista_previa import draw_part, load_data, part_for  # noqa: E402

SIZE = "32x48"
NAME = "infectado_comum_" + SIZE


def frame_indices(data, base, anim, frame):
    """Quadro como matriz de índices da paleta (camadas achatadas, de baixo para cima)."""
    scale = base["amp"] if anim["amp"] else 1
    frame = frame if isinstance(frame, dict) else {}
    canvas = [[0] * base["w"] for _ in range(base["h"])]
    for layer in data["LAYERS"]:
        for slot in layer["parts"]:
            dx, dy = frame.get(slot, [0, 0])
            part = part_for(data, base, anim, frame, slot)
            draw_part(canvas, base, data["KEYS"], part, dx * scale, dy * scale)
    return canvas


def main(lua_path, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    data = load_data(lua_path)
    base = data["BASES"][SIZE]
    w, h = base["w"], base["h"]
    frames, tags = [], []
    for anim in data["ANIMS"]:
        start = len(frames)
        for f in anim["frames"]:
            ms = (f.get("ms") if isinstance(f, dict) else None) or anim["ms"]
            frames.append((frame_indices(data, base, anim, f), int(ms)))
        tags.append({"name": anim["name"], "from": start, "to": len(frames) - 1,
                     "direction": "forward", "color": "#000000ff"})

    sheet = Image.new("P", (w * len(frames), h), 0)
    pal = []
    for hexc in data["PALETTE"]:
        pal += [int(hexc[0:2], 16), int(hexc[2:4], 16), int(hexc[4:6], 16)]
    sheet.putpalette(pal)
    for i, (canvas, _ms) in enumerate(frames):
        img = Image.new("P", (w, h), 0)
        img.putpalette(pal)
        img.putdata([v for row in canvas for v in row])
        sheet.paste(img, (i * w, 0))
    png = NAME + ".png"
    sheet.save(os.path.join(out_dir, png), transparency=0)

    out = {
        "frames": [{
            "filename": "%s %d.aseprite" % (NAME, i),
            "frame": {"x": i * w, "y": 0, "w": w, "h": h},
            "rotated": False,
            "trimmed": False,
            "spriteSourceSize": {"x": 0, "y": 0, "w": w, "h": h},
            "sourceSize": {"w": w, "h": h},
            "duration": ms,
        } for i, (_c, ms) in enumerate(frames)],
        "meta": {
            "app": "scripts/art/aseprite/infectado_folha.py",
            "version": "1",
            "image": png,
            "format": "I8",
            "size": {"w": w * len(frames), "h": h},
            "scale": "1",
            "frameTags": tags,
        },
    }
    with open(os.path.join(out_dir, NAME + ".json"), "w", encoding="utf-8") as fh:
        json.dump(out, fh, indent=1, ensure_ascii=False)
        fh.write("\n")
    print("ok:", NAME, len(frames), "quadros ->", out_dir)


if __name__ == "__main__":
    main(*sys.argv[1:3])
