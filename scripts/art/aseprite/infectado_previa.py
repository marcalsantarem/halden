"""Prévia do infectado comum sem o Aseprite.

Lê o bloco de dados de infectado_comum.lua (mesmo leitor e mesma montagem de
protagonista_previa.py, que precisa estar na mesma pasta) e grava:
  - folha_32x48.png: todos os quadros lado a lado, ampliados (×6);
  - <anim>_32x48.gif: animação ampliada, com o tempo de cada quadro;
  - direcoes.png e direcoes_<idle|walk>.gif: frente, costas e perfil lado a lado
    (quando houver as tags *_down, *_up e *_side), com o tempo de cada quadro;
  - comparacao.png: referência reduzida (folha do dono com frente, costas e perfil)
    ao lado do primeiro quadro de cada vista;
  - lado_a_lado.png e lado_a_lado_<anim>.gif: protagonista e infectado no
    tamanho padrão (32x48), na mesma escala.

Uso: python3 -I infectado_previa.py <infectado_comum.lua> <pasta_saida>
         [referencia.png] [protagonista.lua]
"""
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from PIL import Image  # noqa: E402

from protagonista_previa import (  # noqa: E402
    BG, SCALE, VIEW_ORDER, load_data, on_bg, render_frames)

SIZE = "32x48"
GAP = 20


def frame_ms(data):
    """Tempo de cada quadro por animação: "ms" do quadro ou da animação."""
    out = {}
    for anim in data["ANIMS"]:
        out[anim["name"]] = [(f.get("ms") if isinstance(f, dict) else None) or anim["ms"]
                             for f in anim["frames"]]
    return out


def row(parts):
    W = sum(p.width for p in parts) + GAP * (len(parts) - 1)
    H = max(p.height for p in parts)
    img = Image.new("RGB", (W, H), BG[:3])
    x = 0
    for p in parts:
        img.paste(p.convert("RGB"), (x, H - p.height))
        x += p.width + GAP
    return img


def save_gif(path, frames, durations):
    big = [f.convert("P", palette=Image.Palette.ADAPTIVE) for f in frames]
    big[0].save(path, save_all=True, append_images=big[1:], duration=durations, loop=0, disposal=2)


def main(lua_path, out_dir, ref_path=None, prot_path=None):
    os.makedirs(out_dir, exist_ok=True)
    data = load_data(lua_path)
    times = frame_ms(data)
    anims = render_frames(data, SIZE)
    all_frames = [f for _, _, imgs in anims for f in imgs]
    w, h = all_frames[0].size
    sheet = Image.new("RGBA", (w * len(all_frames), h), (0, 0, 0, 0))
    for i, f in enumerate(all_frames):
        sheet.paste(f, (i * w, 0))
    on_bg(sheet).save(os.path.join(out_dir, "folha_%s.png" % SIZE))
    for name, _ms, imgs in anims:
        save_gif(os.path.join(out_dir, "%s_%s.gif" % (name, SIZE)),
                 [on_bg(f) for f in imgs], times[name])
    first = on_bg(all_frames[0])
    inf = dict((n, imgs) for n, _ms, imgs in anims)
    views = [v for v in VIEW_ORDER if "idle_" + v in inf]
    firsts = [on_bg(inf["idle_" + v][0]) for v in views]
    if len(views) == len(VIEW_ORDER):
        row(firsts).save(os.path.join(out_dir, "direcoes.png"))
        for kind in ("idle", "walk"):
            names = ["%s_%s" % (kind, v) for v in views]
            frames, durs = synced([inf[n] for n in names], [times[n] for n in names])
            save_gif(os.path.join(out_dir, "direcoes_%s.gif" % kind), frames, durs)
    if ref_path:
        ref = Image.open(ref_path).convert("RGB")
        box = ref.crop((0, 250, ref.width, 1830))
        ref_s = box.resize((round(box.width * first.height / box.height), first.height),
                           Image.Resampling.LANCZOS)
        row([ref_s] + firsts).save(os.path.join(out_dir, "comparacao.png"))
    if prot_path:
        prot_data = load_data(prot_path)
        prot_ms = frame_ms(prot_data)
        prot = dict((n, imgs) for n, _ms, imgs in render_frames(prot_data, SIZE))
        pf = prot["idle_down"][0]
        # tamanho padrão (×1) em cima, ampliado (×SCALE) embaixo
        small = row([on_bg(pf, 1), on_bg(all_frames[0], 1)])
        big = row([on_bg(pf), first])
        out = Image.new("RGB", (big.width, small.height + GAP + big.height), BG[:3])
        out.paste(small, (0, 0))
        out.paste(big, (0, small.height + GAP))
        out.save(os.path.join(out_dir, "lado_a_lado.png"))
        for name in ("idle_down", "walk_down"):
            if name not in prot or name not in inf:
                continue
            frames, durs = synced([prot[name], inf[name]], [prot_ms[name], times[name]])
            save_gif(os.path.join(out_dir, "lado_a_lado_%s.gif" % name), frames, durs)
    print("ok:", SIZE, "->", out_dir)


def synced(seqs, mss):
    """Animações lado a lado, cada uma no seu ritmo: quadros a cada 20 ms num ciclo comum."""
    total = max(sum(m) for m in mss) * 2
    frames, durs = [], []
    for t in range(0, total, 20):
        img = row([on_bg(seq[pick(ms, t)]) for seq, ms in zip(seqs, mss)])
        if frames and img.tobytes() == frames[-1].tobytes():
            durs[-1] += 20
        else:
            frames.append(img)
            durs.append(20)
    return frames, durs


def pick(durations, t):
    t %= sum(durations)
    for i, d in enumerate(durations):
        if t < d:
            return i
        t -= d
    return len(durations) - 1


if __name__ == "__main__":
    main(*sys.argv[1:5])
