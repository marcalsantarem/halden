"""Sons do Ashford gerados por script (T-109, decisão 62): horror contido, cidade pequena abandonada.

Uso: python3 -I scripts/audio/gerar_sons.py [--saida <pasta>]   (padrão: assets/audio/)

Tudo é sintetizado aqui (Python + numpy), sem baixar nada. Determinístico: cada som usa uma
semente fixa, então mesma entrada, mesma saída. Grava WAV PCM 16-bit mono 22050 Hz e o manifesto
sons.json (contrato com o jogo). Sons em loop levam um bloco "smpl" com os pontos de loop, que a
Godot lê na importação (modo "Detect From WAV"); o fim de cada loop é dobrado sobre o começo,
então a emenda não estala.
"""
import argparse
import json
import os
import struct
import sys
import wave
import zlib

sys.dont_write_bytecode = True

import numpy as np  # noqa: E402

SR = 22050
RAIZ = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SAIDA_PADRAO = os.path.join(RAIZ, "assets", "audio")


# ---------------------------------------------------------------- utilitários

def rng(nome):
    return np.random.default_rng(zlib.crc32(nome.encode("utf-8")))


def tempo(dur):
    return np.arange(int(round(dur * SR))) / SR


def amostras(dur):
    return int(round(dur * SR))


def filtro(x, ganho):
    """Filtra no domínio da frequência; ganho(f) -> array. Circular: preserva loops."""
    n = len(x)
    esp = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    return np.fft.irfft(esp * ganho(f), n)


def passa_faixa(x, lo, hi, suave=0.25):
    def g(f):
        a = 1 / (1 + (lo / np.maximum(f, 1e-3)) ** (2 / suave)) if lo > 0 else 1.0
        b = 1 / (1 + (f / hi) ** (2 / suave))
        return a * b
    return filtro(x, g)


def passa_baixa(x, hi, suave=0.5):
    return passa_faixa(x, 0, hi, suave)


def ressonancias(x, picos):
    """Soma de formantes/ressonâncias gaussianas: [(freq, largura, ganho)]."""
    def g(f):
        out = np.zeros_like(f)
        for fc, bw, k in picos:
            out += k * np.exp(-0.5 * ((f - fc) / bw) ** 2)
        return out
    return filtro(x, g)


def marrom(r, n):
    """Ruído grave (1/f²), periódico."""
    return filtro(r.standard_normal(n), lambda f: 1 / np.maximum(f, 20.0))


def rosa(r, n):
    return filtro(r.standard_normal(n), lambda f: 1 / np.sqrt(np.maximum(f, 20.0)))


def env_exp(n, tau, ataque=0.002):
    t = np.arange(n) / SR
    e = np.exp(-t / tau)
    na = max(1, int(ataque * SR))
    e[:na] *= np.linspace(0, 1, na)
    return e


def env_ad(n, ataque, queda):
    """Sobe em 'ataque' s, desce até 0 no fim (curva suave)."""
    e = np.ones(n)
    na = min(n, max(1, int(ataque * SR)))
    e[:na] = np.sin(np.linspace(0, np.pi / 2, na)) ** 2
    nq = min(n - na, max(1, int(queda * SR)))
    e[n - nq:] *= np.cos(np.linspace(0, np.pi / 2, nq)) ** 2
    return e


def osc(freq, n, forma="seno", fase=0.0):
    """Oscilador com frequência variável (freq escalar ou array)."""
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    ph = 2 * np.pi * np.cumsum(f) / SR + fase
    if forma == "seno":
        return np.sin(ph)
    if forma == "serra":
        # serra com poucas harmônicas (soa mais escura)
        return sum(np.sin(k * ph) / k for k in range(1, 9))
    if forma == "tri":
        return sum(((-1) ** ((k - 1) // 2)) * np.sin(k * ph) / k ** 2 for k in range(1, 12, 2))
    raise ValueError(forma)


def colocar(buf, som, inicio, circular=False):
    i = int(round(inicio * SR))
    n = len(som)
    if circular:
        idx = (np.arange(n) + i) % len(buf)
        np.add.at(buf, idx, som)
    else:
        fim = min(len(buf), i + n)
        if fim > i:
            buf[i:fim] += som[:fim - i]
    return buf


def eco(x, atrasos=((0.045, 0.35), (0.11, 0.22), (0.19, 0.12)), circular=False):
    y = x.copy()
    for d, g in atrasos:
        k = int(d * SR)
        if circular:
            y += g * np.roll(x, k)
        else:
            y[k:] += g * x[:-k]
    return y


def cauda(dur_extra, x, tau):
    """Acrescenta silêncio e uma cauda de reverberação simples (ruído filtrado convolvido)."""
    n = len(x) + amostras(dur_extra)
    y = np.zeros(n)
    y[:len(x)] = x
    r = np.random.default_rng(len(x))
    ir = r.standard_normal(amostras(tau * 4)) * env_exp(amostras(tau * 4), tau)
    ir = passa_baixa(ir, 3000)
    ir[0] = 0
    wet = np.fft.irfft(np.fft.rfft(y, 2 * n) * np.fft.rfft(ir, 2 * n), 2 * n)[:n]
    return y + 0.08 * wet / (np.max(np.abs(wet)) + 1e-9) * np.max(np.abs(y))


def normalizar(x, pico_db):
    x = x - np.mean(x)
    p = np.max(np.abs(x)) + 1e-12
    return x * (10 ** (pico_db / 20) / p)


def fades(x, ini=0.002, fim=0.01):
    x = x.copy()
    a, b = max(1, amostras(ini)), max(1, amostras(fim))
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b)
    return x


def lfo(n, ciclos, fase=0.0):
    """Senoide com número inteiro de ciclos em n amostras (fecha o loop)."""
    return np.sin(2 * np.pi * ciclos * np.arange(n) / n + fase)


def nota(hz_ou_midi):
    return 440.0 * 2 ** ((hz_ou_midi - 69) / 12)


# ---------------------------------------------------------------- jogador

def passo(tipo, var):
    r = rng(f"passo_{tipo}_{var}")
    pit = 1 + 0.06 * (var - 1) + r.uniform(-0.03, 0.03)
    if tipo == "terra":
        n = amostras(0.22)
        baque = passa_baixa(r.standard_normal(n), 260 * pit) * env_exp(n, 0.035)
        grao = passa_faixa(r.standard_normal(n), 900 * pit, 3200 * pit) * env_exp(n, 0.05)
        grao *= (r.random(n) < 0.35)
        x = baque * 1.0 + grao * 0.25
    elif tipo == "asfalto":
        n = amostras(0.16)
        clique = passa_faixa(r.standard_normal(n), 1400 * pit, 5200 * pit) * env_exp(n, 0.012)
        baque = passa_baixa(r.standard_normal(n), 350 * pit) * env_exp(n, 0.02)
        raspa = passa_faixa(r.standard_normal(n), 2500, 7000) * env_exp(n, 0.04) * 0.15
        x = clique * 0.7 + baque * 0.8 + raspa
    else:  # madeira
        n = amostras(0.26)
        e = env_exp(n, 0.06)
        tom = (osc(170 * pit, n) * 0.8 + osc(395 * pit, n) * 0.35 + osc(730 * pit, n) * 0.12) * e
        golpe = passa_baixa(r.standard_normal(n), 900) * env_exp(n, 0.012)
        x = tom * 0.6 + golpe * 0.6
    return fades(normalizar(x, -3.0 - r.uniform(0, 1.5)))


def respirar_ferido():
    r = rng("respirar_ferido")
    dur = 3.2
    n = amostras(dur)
    buf = np.zeros(n)
    # duas respirações curtas e trêmulas: inspira (mais aguda), expira (mais grave, com tremor)
    for k, (ini, d, lo, hi, g) in enumerate([(0.05, 0.55, 900, 2800, 0.8), (0.65, 0.85, 500, 1900, 1.0),
                                              (1.65, 0.5, 950, 2900, 0.7), (2.2, 0.8, 480, 1800, 0.9)]):
        m = amostras(d)
        e = env_ad(m, d * 0.35, d * 0.6)
        tremor = 1 + 0.35 * np.sin(2 * np.pi * (7 + k) * np.arange(m) / SR)
        s = passa_faixa(r.standard_normal(m), lo, hi) * e * tremor * g
        # um fio de voz (gemido baixo) na expiração
        if k % 2 == 1:
            s += 0.12 * ressonancias(osc(118 + 6 * k, m, "serra"), [(500, 120, 1), (1100, 200, .5)]) * e
        colocar(buf, s, ini, circular=True)
    return normalizar(buf, -6.0)


def dano_jogador():
    r = rng("dano_jogador")
    n = amostras(0.45)
    baque = passa_baixa(r.standard_normal(n), 220) * env_exp(n, 0.05)
    f0 = np.linspace(190, 120, n)
    voz = ressonancias(osc(f0, n, "serra"), [(650, 150, 1), (1150, 220, .6), (2500, 300, .2)])
    voz *= env_ad(n, 0.02, 0.3)
    x = baque * 1.0 + voz * 0.45
    return fades(normalizar(x, -1.0))


def morte_jogador():
    r = rng("morte_jogador")
    n = amostras(2.2)
    t = np.arange(n) / SR
    f0 = 150 * np.exp(-t / 1.4) + 60
    voz = ressonancias(osc(f0 * (1 + 0.01 * np.sin(2 * np.pi * 5 * t)), n, "serra"),
                       [(600, 160, 1), (1000, 200, .5)]) * env_ad(n, 0.05, 1.2) * (t < 1.3)
    queda = np.zeros(n)
    colocar(queda, passa_baixa(r.standard_normal(amostras(0.5)), 180) * env_exp(amostras(0.5), 0.09), 1.15)
    colocar(queda, passa_baixa(r.standard_normal(amostras(0.3)), 300) * env_exp(amostras(0.3), 0.04) * .5, 1.4)
    drone = osc(55, n) * env_ad(n, 0.8, 1.0) * 0.25
    x = voz * 0.5 + queda * 1.2 + drone
    return fades(normalizar(cauda(0.3, x, 0.25), -1.0), fim=0.2)


# ---------------------------------------------------------------- armas

def tiro_pistola():
    r = rng("tiro_pistola")
    n = amostras(0.7)
    estalo = r.standard_normal(n) * env_exp(n, 0.006, 0.0003)
    corpo = passa_faixa(r.standard_normal(n), 150, 2500) * env_exp(n, 0.06, 0.0005)
    boom = osc(np.linspace(110, 55, n), n) * env_exp(n, 0.09)
    x = estalo * 0.9 + corpo * 0.8 + boom * 0.9
    x = eco(x, ((0.06, 0.3), (0.14, 0.18), (0.25, 0.1)))
    return fades(normalizar(np.tanh(1.8 * x / np.max(np.abs(x))), -0.5), ini=0.0005, fim=0.1)


def clique_metal(r, dur=0.05, base=2600, g=1.0):
    n = amostras(dur)
    s = passa_faixa(r.standard_normal(n), base * 0.6, base * 2.2) * env_exp(n, 0.006, 0.0003)
    s += (osc(base, n) * 0.4 + osc(base * 1.53, n) * 0.25) * env_exp(n, 0.015)
    return s * g


def recarga_pistola():
    r = rng("recarga_pistola")
    buf = np.zeros(amostras(1.0))
    colocar(buf, clique_metal(r, 0.06, 2100, 0.8), 0.02)            # trava solta
    colocar(buf, passa_faixa(r.standard_normal(amostras(0.12)), 700, 3000)
            * env_ad(amostras(0.12), 0.02, 0.08) * 0.25, 0.08)      # carregador desliza
    colocar(buf, clique_metal(r, 0.07, 1800, 1.0), 0.42)            # carregador entra
    colocar(buf, passa_faixa(r.standard_normal(amostras(0.09)), 1500, 5000)
            * env_ad(amostras(0.09), 0.03, 0.05) * 0.3, 0.68)       # ferrolho
    colocar(buf, clique_metal(r, 0.06, 3000, 0.9), 0.77)
    return fades(normalizar(buf, -2.0))


def pistola_vazia():
    r = rng("pistola_vazia")
    return fades(normalizar(clique_metal(r, 0.12, 2400, 1.0), -4.0))


def sopro(r, dur, f_ini, f_fim, g=1.0):
    n = amostras(dur)
    x = r.standard_normal(n)
    # varredura de passa-faixa por blocos
    out = np.zeros(n)
    blocos = 8
    tam = n // blocos + 1
    for b in range(blocos):
        a, z = b * tam, min(n, (b + 1) * tam)
        if a >= n:
            break
        fc = f_ini + (f_fim - f_ini) * (b + .5) / blocos
        out[a:z] = passa_faixa(x, fc * 0.6, fc * 1.6)[a:z]
    return out * env_ad(n, dur * 0.6, dur * 0.4) * g


def golpe_pe_de_cabra():
    r = rng("golpe_pe_de_cabra")
    buf = np.zeros(amostras(0.65))
    colocar(buf, sopro(r, 0.2, 500, 1800, 0.5), 0.0)
    m = amostras(0.45)
    impacto = passa_baixa(r.standard_normal(m), 400) * env_exp(m, 0.04) * 1.0
    anel = (osc(820, m) * .5 + osc(1370, m) * .35 + osc(2230, m) * .2) * env_exp(m, 0.08) * 0.35
    colocar(buf, impacto + anel, 0.18)
    return fades(normalizar(buf, -1.0))


def empurrao():
    r = rng("empurrao")
    buf = np.zeros(amostras(0.4))
    colocar(buf, sopro(r, 0.16, 300, 900, 0.4), 0.0)
    m = amostras(0.25)
    colocar(buf, passa_baixa(r.standard_normal(m), 300) * env_exp(m, 0.035), 0.12)
    colocar(buf, passa_faixa(r.standard_normal(m), 1500, 4000) * env_exp(m, 0.03) * 0.12, 0.12)
    return fades(normalizar(buf, -2.0))


# ---------------------------------------------------------------- infectados

def voz_infectada(r, n, f0, aspereza=0.5, formantes=None):
    t = np.arange(n) / SR
    jitter = passa_baixa(r.standard_normal(n), 25) * 0.6
    f = np.asarray(f0) * (1 + 0.03 * jitter / (np.std(jitter) + 1e-9))
    src = osc(f, n, "serra")
    src += aspereza * passa_faixa(r.standard_normal(n), 200, 3000) * 0.6
    # “ronco”: modulação rápida de amplitude
    src *= 1 + 0.4 * np.sin(2 * np.pi * 31 * t)
    formantes = formantes or [(420, 120, 1.0), (900, 180, 0.6), (2300, 300, 0.25)]
    return ressonancias(src, formantes)


def infectado_gemido():
    r = rng("infectado_gemido")
    dur = 3.0
    n = amostras(dur)
    f0 = 82 + 8 * lfo(n, 1) + 4 * lfo(n, 3, 1.0)
    # voz periódica: gerada no comprimento exato do loop, filtragem circular
    v = voz_infectada(r, n, f0, 0.7, [(380, 110, 1.0), (780, 160, 0.55), (2100, 260, 0.2)])
    amp = 0.55 + 0.45 * (0.5 + 0.5 * lfo(n, 2, -np.pi / 2)) ** 1.5
    x = v * amp
    # fecha a emenda: osc não é exatamente periódico; troca o fim pelo começo com fade cruzado
    return normalizar(emenda(x, 0.12), -4.0)


def emenda(x, cruz):
    """Fade cruzado entre fim e início (para sons não periódicos virarem loop)."""
    k = amostras(cruz)
    y = x[:len(x) - k].copy()
    ramp = np.sin(np.linspace(0, np.pi / 2, k)) ** 2
    y[:k] = x[:k] * ramp + x[len(x) - k:] * (1 - ramp)
    return y


def infectado_alerta():
    r = rng("infectado_alerta")
    n = amostras(1.0)
    t = np.arange(n) / SR
    f0 = 110 + 170 * (1 - np.exp(-t / 0.25))
    v = voz_infectada(r, n, f0, 0.9, [(600, 160, 1.0), (1300, 220, 0.7), (2700, 350, 0.35)])
    x = v * env_ad(n, 0.12, 0.45)
    x = np.tanh(2.0 * x / np.max(np.abs(x)))
    return fades(normalizar(eco(x), -1.0), fim=0.05)


def infectado_ataque():
    r = rng("infectado_ataque")
    n = amostras(0.6)
    t = np.arange(n) / SR
    v = voz_infectada(r, n, 150 - 40 * t, 1.2, [(700, 200, 1.0), (1500, 260, 0.6)])
    x = v * env_ad(n, 0.03, 0.35)
    x = np.tanh(2.5 * x / np.max(np.abs(x)))
    x += sopro(r, 0.6, 600, 1500, 0.3)
    return fades(normalizar(x, -1.0))


def infectado_dano():
    r = rng("infectado_dano")
    n = amostras(0.4)
    t = np.arange(n) / SR
    v = voz_infectada(r, n, 130 - 30 * t, 0.8) * env_ad(n, 0.015, 0.3)
    umido = passa_baixa(r.standard_normal(n), 600) * env_exp(n, 0.03)
    umido *= 1 + (r.random(n) < 0.2)
    return fades(normalizar(v * 0.7 + umido * 0.8, -1.5))


def infectado_morte():
    r = rng("infectado_morte")
    n = amostras(2.0)
    t = np.arange(n) / SR
    f0 = 120 * np.exp(-t / 0.9) + 45
    v = voz_infectada(r, n, f0, 0.9) * env_ad(n, 0.05, 1.3) * (t < 1.5)
    queda = np.zeros(n)
    colocar(queda, passa_baixa(r.standard_normal(amostras(0.5)), 200) * env_exp(amostras(0.5), 0.08), 1.25)
    return fades(normalizar(v * 0.7 + queda * 1.1, -1.0), fim=0.2)


def ferido_fala():
    r = rng("ferido_fala")
    dur = 2.8
    n = amostras(dur)
    buf = np.zeros(n)
    vogais = [(700, 1200), (400, 2000), (500, 900), (300, 2300), (600, 1000)]
    tpos = 0.1
    i = 0
    while tpos < dur - 0.35:
        d = r.uniform(0.14, 0.28)
        m = amostras(d)
        f1, f2 = vogais[int(r.integers(len(vogais)))]
        f0 = 135 + r.uniform(-12, 8) - 25 * np.arange(m) / m
        s = ressonancias(osc(f0, m, "serra"), [(f1, 90, 1), (f2, 150, .45), (2800, 300, .1)])
        s += 0.25 * passa_faixa(r.standard_normal(m), 1500, 4000)  # sussurro
        s *= env_ad(m, 0.03, d * 0.5) * r.uniform(0.5, 1.0)
        colocar(buf, s, tpos)
        tpos += d + (r.uniform(0.25, 0.5) if i % 3 == 2 else r.uniform(0.02, 0.08))
        i += 1
    return fades(normalizar(passa_baixa(buf, 2500), -4.0), fim=0.1)


# ---------------------------------------------------------------- mundo

def rangido(r, dur, f_ini, f_fim, ressoa=(650, 1400), g=1.0):
    """Atrito com saltos (stick-slip): trem de pulsos irregular filtrado por ressonâncias."""
    n = amostras(dur)
    taxa = np.linspace(f_ini, f_fim, n) * (1 + 0.15 * passa_baixa(r.standard_normal(n), 8) * 3)
    ph = np.cumsum(taxa) / SR
    pulsos = np.diff(np.floor(ph), prepend=0.0) * (0.6 + 0.4 * r.random(n))
    s = ressonancias(pulsos, [(ressoa[0], 60, 1.0), (ressoa[1], 120, 0.6), (ressoa[0] * 3.1, 200, 0.3)])
    return s * env_ad(n, dur * 0.15, dur * 0.3) * g


def porta_abrir():
    r = rng("porta_abrir")
    buf = np.zeros(amostras(1.5))
    m = amostras(0.12)
    colocar(buf, clique_metal(r, 0.08, 1500, 0.6), 0.0)  # trinco
    colocar(buf, rangido(r, 1.0, 35, 90, (580, 1250), 1.0), 0.1)
    colocar(buf, passa_baixa(r.standard_normal(m), 250) * env_exp(m, 0.03) * 0.4, 1.2)
    return fades(normalizar(cauda(0.1, buf, 0.2), -2.0), fim=0.1)


def porta_trancada():
    r = rng("porta_trancada")
    buf = np.zeros(amostras(0.6))
    for k, ini in enumerate([0.0, 0.11, 0.2, 0.33]):
        m = amostras(0.1)
        s = clique_metal(r, 0.1, 1300 + 120 * k, 0.8)
        s += passa_baixa(r.standard_normal(m), 350) * env_exp(m, 0.02) * 0.7
        colocar(buf, s * (1 - 0.15 * k), ini)
    return fades(normalizar(buf, -2.0))


def forcar():
    r = rng("forcar")
    buf = np.zeros(amostras(1.3))
    colocar(buf, rangido(r, 0.75, 25, 60, (450, 1000), 1.0), 0.0)
    m = amostras(0.35)
    estalo = r.standard_normal(m) * env_exp(m, 0.01, 0.0003)
    estalo += passa_baixa(r.standard_normal(m), 700) * env_exp(m, 0.05)
    lascas = passa_faixa(r.standard_normal(m), 2000, 6000) * env_exp(m, 0.06) * (r.random(m) < 0.1)
    colocar(buf, estalo + lascas * 0.6, 0.78)
    return fades(normalizar(buf, -1.0))


def item_pegar():
    r = rng("item_pegar")
    buf = np.zeros(amostras(0.3))
    m = amostras(0.18)
    colocar(buf, passa_faixa(r.standard_normal(m), 800, 4000) * env_ad(m, 0.05, 0.1) * 0.5, 0.0)
    colocar(buf, clique_metal(r, 0.05, 2000, 0.5), 0.12)
    return fades(normalizar(buf, -4.0))


def documento_abrir():
    r = rng("documento_abrir")
    n = amostras(0.55)
    crepita = (r.random(n) < 0.06) * r.standard_normal(n)
    crepita = passa_faixa(crepita, 1500, 8000)
    folha = passa_faixa(r.standard_normal(n), 2000, 7000) * 0.3
    x = (crepita + folha) * env_ad(n, 0.12, 0.3) * (1 + 0.5 * np.sin(2 * np.pi * 9 * np.arange(n) / SR))
    return fades(normalizar(x, -5.0))


def sino(freq, dur, g=1.0):
    n = amostras(dur)
    parciais = [(1, 1.0, 1.0), (2.0, 0.4, 0.6), (2.76, 0.25, 0.45), (5.4, 0.1, 0.25)]
    return sum(osc(freq * m, n) * a * env_exp(n, dur * 0.35 * k) for m, a, k in parciais) * g


def salvar():
    buf = np.zeros(amostras(2.2))
    colocar(buf, sino(nota(62), 1.8, 0.8), 0.0)   # ré
    colocar(buf, sino(nota(69), 1.6, 0.5), 0.35)  # lá
    return fades(normalizar(cauda(0.0, passa_baixa(buf, 3500), 0.4), -4.0), fim=0.3)


def bau():
    r = rng("bau")
    buf = np.zeros(amostras(1.0))
    colocar(buf, rangido(r, 0.5, 30, 55, (380, 900), 0.8), 0.0)
    m = amostras(0.4)
    tom = (osc(140, m) * .7 + osc(310, m) * .3) * env_exp(m, 0.06)
    tom += passa_baixa(r.standard_normal(m), 600) * env_exp(m, 0.02)
    colocar(buf, tom, 0.5)
    return fades(normalizar(buf, -2.0))


# ---------------------------------------------------------------- ui

def ui_tom(freqs, dur_nota, g=1.0):
    buf = np.zeros(amostras(dur_nota * len(freqs) + 0.03))
    for i, f in enumerate(freqs):
        m = amostras(dur_nota + 0.03)
        s = (osc(f, m, "tri") + 0.2 * osc(2 * f, m)) * env_exp(m, dur_nota * 0.4, 0.002)
        colocar(buf, s, i * dur_nota)
    return fades(normalizar(buf * g, -6.0))


def ui_mover():
    return ui_tom([nota(81)], 0.05)


def ui_confirmar():
    return ui_tom([nota(74), nota(81)], 0.07)


def ui_voltar():
    return ui_tom([nota(76), nota(69)], 0.06)


# ---------------------------------------------------------------- ambiente (loops)

def amb_vento():
    r = rng("amb_vento")
    n = amostras(12.0)
    base = passa_baixa(marrom(r, n), 500)
    base /= np.std(base)
    rajada = 0.6 + 0.4 * (0.5 + 0.5 * lfo(n, 2)) * (0.7 + 0.3 * lfo(n, 5, 1.3))
    assobio = ressonancias(r.standard_normal(n), [(700, 40, 1.0), (1050, 50, 0.5)])
    assobio /= np.std(assobio)
    x = base * rajada + 0.12 * assobio * (0.5 + 0.5 * lfo(n, 3, 2.0)) ** 2
    return normalizar(x, -6.0)


def amb_floresta():
    r = rng("amb_floresta")
    n = amostras(14.0)
    vento = passa_baixa(marrom(r, n), 400)
    vento /= np.std(vento)
    folhas = passa_faixa(r.standard_normal(n), 2500, 7000)
    folhas /= np.std(folhas)
    folhas *= (0.5 + 0.5 * lfo(n, 4, 0.7)) ** 3
    x = vento * (0.8 + 0.2 * lfo(n, 2)) * 0.6 + folhas * 0.12
    # galhos estalando e um pássaro distante, raros
    for ini in (2.3, 9.1):
        m = amostras(0.08)
        colocar(x, passa_faixa(r.standard_normal(m), 1200, 4000) * env_exp(m, 0.01) * 0.8, ini, True)
    for ini in (5.4, 5.75):
        m = amostras(0.22)
        tt = np.arange(m) / SR
        canto = osc(2600 - 900 * tt / tt[-1], m) * env_ad(m, 0.03, 0.15) * 0.18
        colocar(x, eco(canto), ini, True)
    return normalizar(x, -8.0)


def amb_chuva():
    r = rng("amb_chuva")
    n = amostras(10.0)
    chiado = passa_faixa(rosa(r, n), 400, 9000)
    chiado /= np.std(chiado)
    x = chiado * (0.9 + 0.1 * lfo(n, 3))
    gotas = np.zeros(n)
    for _ in range(140):
        m = amostras(0.03)
        f = r.uniform(1500, 4500)
        colocar(gotas, osc(f, m) * env_exp(m, 0.006) * r.uniform(0.3, 1.0), r.uniform(0, 10.0), True)
    x += gotas * 0.6
    x += 0.4 * passa_baixa(marrom(r, n), 150) / 50  # ronco distante
    return normalizar(x, -8.0)


def amb_noite():
    r = rng("amb_noite")
    dur = 10.0
    n = amostras(dur)
    x = passa_baixa(marrom(r, n), 250)
    x = x / np.std(x) * 0.25
    # grilos: pulsos de 4,3 kHz em trios, ritmo irregular
    for g, (f, ritmo) in enumerate([(4300, 0.9), (3900, 1.3)]):
        tpos = r.uniform(0, 0.5)
        while tpos < dur:
            for k in range(3):
                m = amostras(0.018)
                p = osc(f, m) * np.sin(np.linspace(0, np.pi, m)) * (0.12 if g else 0.18)
                colocar(x, p, tpos + k * 0.028, True)
            tpos += ritmo * r.uniform(0.8, 1.2)
    # uma coruja distante
    for ini in (6.2, 6.7):
        m = amostras(0.35)
        tt = np.arange(m) / SR
        colocar(x, osc(370 - 30 * tt, m) * env_ad(m, 0.06, 0.2) * 0.15, ini, True)
    return normalizar(x, -9.0)


def amb_interior():
    r = rng("amb_interior")
    n = amostras(10.0)
    x = passa_baixa(marrom(r, n), 180)
    x = x / np.std(x) * 0.6
    x += 0.08 * osc(50 * 1.0, n) + 0.04 * osc(100.0, n)  # zumbido da rede (ciclos inteiros em 10 s)
    colocar(x, rangido(r, 0.6, 20, 30, (300, 700), 0.6), 4.0, True)  # madeira assentando
    m = amostras(0.2)
    colocar(x, passa_baixa(r.standard_normal(m), 400) * env_exp(m, 0.03) * 0.3, 7.6, True)
    return normalizar(x, -10.0)


# ---------------------------------------------------------------- música (loops)

def pad(midis, n, r, g=1.0):
    out = np.zeros(n)
    for i, m in enumerate(midis):
        f = nota(m)
        for d in (-0.12, 0.0, 0.12):  # leve desafinação (coro)
            fa = f * 2 ** (d / 12)
            # arredonda a frequência para fechar ciclos inteiros no loop
            fa = round(fa * n / SR) * SR / n
            out += osc(fa, n, "serra", fase=r.uniform(0, 6.28)) / (1 + i * 0.3)
    return passa_baixa(out, 900) * g


def piano(midi, dur):
    n = amostras(dur)
    f = nota(midi)
    s = sum(osc(f * k * (1 + 0.0004 * k * k), n) * a * env_exp(n, dur * 0.5 / k)
            for k, a in [(1, 1.0), (2, 0.45), (3, 0.2), (4, 0.1)])
    return s * env_ad(n, 0.004, dur * 0.3)


def musica_menu():
    r = rng("musica_menu")
    dur = 24.0
    n = amostras(dur)
    # ré menor: Dm – Bb – Gm – A(sus), 6 s cada, pad muito baixo
    acordes = [[38, 50, 53, 57], [34, 50, 53, 58], [31, 50, 55, 58], [33, 52, 57, 62]]
    x = np.zeros(n)
    seg = n // 4
    for i, ac in enumerate(acordes):
        p = pad(ac, seg + amostras(1.5), r) * env_ad(seg + amostras(1.5), 1.5, 1.5)
        colocar(x, p, i * 6.0, True)
    x /= np.max(np.abs(x))
    x *= 0.5 * (0.85 + 0.15 * lfo(n, 6))
    # notas esparsas de piano (melodia lenta), com eco circular
    mel = [(1.0, 74), (3.5, 72), (4.2, 69), (7.0, 70), (9.6, 69), (13.0, 67), (15.5, 65),
           (16.2, 67), (19.0, 69), (21.5, 64)]
    pn = np.zeros(n)
    for t0, m in mel:
        colocar(pn, piano(m, 3.0) * r.uniform(0.7, 1.0), t0, True)
    pn = eco(pn, ((0.37, 0.35), (0.74, 0.18), (1.11, 0.09)), circular=True)
    x += 0.35 * pn / np.max(np.abs(pn))
    return normalizar(x, -6.0)


def musica_tensao():
    r = rng("musica_tensao")
    dur = 16.0
    n = amostras(dur)
    # drone grave com cluster dissonante (ré, mi bemol), pulsação de coração a 60 bpm
    x = pad([26, 38, 39], n, r) * (0.8 + 0.2 * lfo(n, 4))
    x /= np.max(np.abs(x))
    batida = np.zeros(n)
    for b in range(16):
        for k, (dt, g) in enumerate([(0.0, 1.0), (0.22, 0.6)]):
            m = amostras(0.25)
            s = osc(np.linspace(65, 45, m), m) * env_exp(m, 0.06) * g
            colocar(batida, s, b * 1.0 + dt, True)
    # cordas agudas tremendo (ruído estreito em 2 notas próximas), crescendo e sumindo
    brilho = ressonancias(r.standard_normal(n), [(nota(86), 6, 1.0), (nota(87), 6, 0.8)])
    brilho /= np.std(brilho)
    brilho *= (0.5 - 0.5 * lfo(n, 1, np.pi / 2)) ** 2 * (1 + 0.3 * lfo(n, 16 * 7))
    x = x * 0.5 + batida * 0.6 + brilho * 0.05
    return normalizar(x, -6.0)


# ---------------------------------------------------------------- catálogo

# id -> (função, barramento, volume_db, loop, variações)
CATALOGO = {
    "passo_terra": (lambda v=1: passo("terra", v), "efeitos", -8.0, False, 3),
    "passo_asfalto": (lambda v=1: passo("asfalto", v), "efeitos", -8.0, False, 3),
    "passo_madeira": (lambda v=1: passo("madeira", v), "efeitos", -8.0, False, 3),
    "respirar_ferido": (respirar_ferido, "efeitos", -10.0, True, 1),
    "dano_jogador": (dano_jogador, "efeitos", -2.0, False, 1),
    "morte_jogador": (morte_jogador, "efeitos", 0.0, False, 1),
    "tiro_pistola": (tiro_pistola, "efeitos", -2.0, False, 1),
    "recarga_pistola": (recarga_pistola, "efeitos", -4.0, False, 1),
    "pistola_vazia": (pistola_vazia, "efeitos", -4.0, False, 1),
    "golpe_pe_de_cabra": (golpe_pe_de_cabra, "efeitos", -2.0, False, 1),
    "empurrao": (empurrao, "efeitos", -4.0, False, 1),
    "infectado_gemido": (infectado_gemido, "efeitos", -8.0, True, 1),
    "infectado_alerta": (infectado_alerta, "efeitos", -3.0, False, 1),
    "infectado_ataque": (infectado_ataque, "efeitos", -3.0, False, 1),
    "infectado_dano": (infectado_dano, "efeitos", -4.0, False, 1),
    "infectado_morte": (infectado_morte, "efeitos", -3.0, False, 1),
    "ferido_fala": (ferido_fala, "efeitos", -6.0, False, 1),
    "porta_abrir": (porta_abrir, "efeitos", -5.0, False, 1),
    "porta_trancada": (porta_trancada, "efeitos", -5.0, False, 1),
    "forcar": (forcar, "efeitos", -4.0, False, 1),
    "item_pegar": (item_pegar, "efeitos", -6.0, False, 1),
    "documento_abrir": (documento_abrir, "efeitos", -6.0, False, 1),
    "salvar": (salvar, "efeitos", -6.0, False, 1),
    "bau": (bau, "efeitos", -5.0, False, 1),
    "ui_mover": (ui_mover, "ui", -10.0, False, 1),
    "ui_confirmar": (ui_confirmar, "ui", -8.0, False, 1),
    "ui_voltar": (ui_voltar, "ui", -8.0, False, 1),
    "amb_floresta": (amb_floresta, "ambiente", -12.0, True, 1),
    "amb_vento": (amb_vento, "ambiente", -12.0, True, 1),
    "amb_chuva": (amb_chuva, "ambiente", -12.0, True, 1),
    "amb_noite": (amb_noite, "ambiente", -12.0, True, 1),
    "amb_interior": (amb_interior, "ambiente", -14.0, True, 1),
    "musica_menu": (musica_menu, "musica", -14.0, True, 1),
    "musica_tensao": (musica_tensao, "musica", -14.0, True, 1),
}


def gravar_wav(caminho, x, loop):
    pcm = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2").tobytes()
    with wave.open(caminho, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm)
    if loop:
        # bloco "smpl" com um loop para frente de 0 ao fim (a Godot detecta na importação e usa o
        # fim como exclusivo: loop_end = nº de amostras, para não pular a última)
        fim = len(x)
        smpl = struct.pack("<9I", 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<6I", 0, 0, 0, fim, 0, 0)
        with open(caminho, "r+b") as f:
            dados = f.read()
            f.seek(0)
            dados += b"smpl" + struct.pack("<I", len(smpl)) + smpl
            dados = dados[:4] + struct.pack("<I", len(dados) - 8) + dados[8:]
            f.write(dados)
            f.truncate()


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--saida", default=SAIDA_PADRAO)
    args = ap.parse_args()
    os.makedirs(args.saida, exist_ok=True)
    manifesto = {}
    total = 0
    for sid, (fn, bus, vol, loop, nvar) in CATALOGO.items():
        arquivos = []
        for v in range(1, nvar + 1):
            x = fn(v) if nvar > 1 else fn()
            nome = sid if v == 1 else f"{sid}_{v}"
            caminho = os.path.join(args.saida, nome + ".wav")
            gravar_wav(caminho, x, loop)
            total += os.path.getsize(caminho)
            arquivos.append(f"res://assets/audio/{nome}.wav")
        item = {"arquivo": arquivos[0], "barramento": bus, "volume_db": vol, "loop": loop}
        if nvar > 1:
            item["variacoes"] = arquivos
        manifesto[sid] = item
    with open(os.path.join(args.saida, "sons.json"), "w", encoding="utf-8") as f:
        json.dump(manifesto, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print(f"{len(manifesto)} ids, {sum(len(m.get('variacoes', [1])) for m in manifesto.values())} arquivos,"
          f" {total / 1024:.0f} KiB em {args.saida}")


if __name__ == "__main__":
    main()
