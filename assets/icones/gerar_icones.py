#!/usr/bin/env python3
"""Gera os ícones provisórios do PWA (144, 180, 192, 512 px) a partir do quadro 0 do
sprite do protagonista, ampliado sem suavização sobre fundo escuro.
Sem o sprite antigo (trocado pelo iso), deriva os que faltam do icone_512.png (T-114: 192 px,
pedido pelo Chrome para instalar).
Uso: python3 assets/icones/gerar_icones.py  (requer Pillow)."""
from pathlib import Path
from PIL import Image

AQUI = Path(__file__).resolve().parent
SPRITE = AQUI.parent / "sprites" / "protagonista_32x48.png"
FUNDO = (11, 11, 14, 255)  # mesmo tom do background_color do preset (#0b0b0e)
FAIXA = (90, 14, 14, 255)  # vermelho escuro no rodapé


def gerar(tamanho: int) -> None:
    quadro = Image.open(SPRITE).convert("RGBA").crop((0, 0, 32, 48))
    quadro = quadro.crop(quadro.getbbox())
    escala = max(1, int(tamanho * 0.8) // quadro.height)
    figura = quadro.resize((quadro.width * escala, quadro.height * escala), Image.NEAREST)
    icone = Image.new("RGBA", (tamanho, tamanho), FUNDO)
    faixa = tamanho // 8
    icone.paste(FAIXA, (0, tamanho - faixa, tamanho, tamanho))
    x = (tamanho - figura.width) // 2
    y = (tamanho - figura.height) // 2
    icone.alpha_composite(figura, (x, y))
    icone.convert("RGB").save(AQUI / f"icone_{tamanho}.png", optimize=True)


def derivar(tamanho: int) -> None:
    base = Image.open(AQUI / "icone_512.png").convert("RGB")
    base.resize((tamanho, tamanho), Image.LANCZOS).save(AQUI / f"icone_{tamanho}.png", optimize=True)


if __name__ == "__main__":
    for t in (144, 180, 192, 512):
        if SPRITE.exists():
            gerar(t)
        elif not (AQUI / f"icone_{t}.png").exists():
            derivar(t)
    print("Ícones gerados em", AQUI)
