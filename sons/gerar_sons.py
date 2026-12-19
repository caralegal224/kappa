"""Gera os sons do jogo por síntese (ruído filtrado, osciladores e envelopes), sem gravações de terceiros.

O dossiê descreve Mybos como "quase silêncio: sem pássaros nem insetos cantando, só chuva, folhas e
vento". Por isso o ambiente é chuva, vento nas folhas e a água; e os bichos têm poucos sons, graves e
curtos. Os sons em laço (chuva, vento, submerso, zumbido) emendam o fim no começo sem estalo.

Todos têm menos de 6 s: no Roblox, áudio mais longo é tratado como música e segue outras regras.
Rode:  python sons/gerar_sons.py  ->  sons/saida/*.ogg (vai para o Roblox com sons/enviar_som.sh e
para a web embutido em web/sons_ogg.js)
"""
import os
import subprocess
import wave

import numpy as np
from scipy import signal

SR = 44100
SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)
rng = np.random.default_rng(7)


def t_(dur):
    return np.arange(int(dur * SR)) / SR


def ruido(dur, cor="branco"):
    n = rng.standard_normal(int(dur * SR))
    if cor == "rosa":      # 1/f aproximado
        b, a = [0.049922035, -0.095993537, 0.050612699, -0.004408786], [1, -2.494956002, 2.017265875, -0.522189400]
        n = signal.lfilter(b, a, n)
    elif cor == "marrom":
        n = np.cumsum(n)
        n = signal.sosfilt(signal.butter(1, 20, "hp", fs=SR, output="sos"), n)
    return n / (np.abs(n).max() + 1e-9)


def filtro(x, tipo, f, ordem=2):
    return signal.sosfilt(signal.butter(ordem, f, tipo, fs=SR, output="sos"), x)


def env(dur, ataque, queda, curva=3.0):
    t = t_(dur)
    e = np.minimum(1, t / max(ataque, 1e-4))
    return e * np.exp(-np.maximum(0, t - ataque) / max(queda, 1e-4) * curva / 3)


def suave(dur, fmax=0.3, prof=0.5):
    """Variação lenta, entre 1 - prof e 1."""
    k = max(4, int(dur * fmax * 4))
    pts = rng.uniform(1 - prof, 1, k)
    return np.interp(np.linspace(0, k - 1, int(dur * SR)), np.arange(k), pts)


def laco(x, cruz=1.0):
    """Emenda o fim no começo: os últimos `cruz` segundos se fundem com os primeiros."""
    n = int(cruz * SR)
    corpo, fim = x[:-n].copy(), x[-n:]
    a = np.linspace(0, 1, n)
    corpo[:n] = corpo[:n] * a + fim * (1 - a)
    return corpo


def normal(x, pico=0.9):
    return x / (np.abs(x).max() + 1e-9) * pico


def celular(x, rms=0.2):
    """Para tocar bem em alto-falante de celular: corta abaixo de ~140 Hz (que ele não reproduz), dá um
    pouco de presença entre 1 e 4 kHz e acerta a energia (rms) com um limitador suave."""
    x = filtro(x, "hp", 140, 2)
    x = x + 0.35 * filtro(x, "bp", [1000, 4000], 1)
    x = x / (np.sqrt(np.mean(x ** 2)) + 1e-9) * rms
    return np.tanh(x * 1.4) / np.tanh(1.4)


def salvar(nome, x):
    x = np.clip(x, -1, 1)
    wav = os.path.join(SAIDA, nome + ".wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    ogg = os.path.join(SAIDA, nome + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", ogg], check=True)
    os.remove(wav)
    print(f"  {nome}.ogg  {len(x) / SR:.1f} s  {os.path.getsize(ogg) // 1024} KB")


# ----------------------------------------------------------------------------- ambiente
def chuva(dur=5.5):
    base = filtro(filtro(ruido(dur + 1, "rosa"), "hp", 500), "lp", 9000) * 0.5 * suave(dur + 1, 0.2, 0.25)
    gotas = np.zeros(int((dur + 1) * SR))
    for _ in range(int(dur * 260)):            # pingos nas folhas: estalos curtos, cada um num tom
        i = rng.integers(0, len(gotas) - 2000)
        k = rng.integers(200, 1200)
        g = rng.standard_normal(k) * np.exp(-np.arange(k) / (k / 6)) * rng.uniform(0.05, 0.4)
        gotas[i:i + k] += filtro(g, "bp", [rng.uniform(1500, 3500), rng.uniform(5000, 9000)], 1)
    return celular(laco(base + gotas), 0.2)


def vento(dur=5.5):
    x = ruido(dur + 1, "rosa")
    sopro = filtro(x, "bp", [250, 2500], 2) * suave(dur + 1, 0.12, 0.85) ** 1.5
    assobio = filtro(ruido(dur + 1), "bp", [700, 1100], 2) * suave(dur + 1, 0.2, 0.95) ** 3 * 0.6
    folhas = filtro(ruido(dur + 1), "bp", [2500, 7000]) * suave(dur + 1, 0.6, 0.95) ** 3 * 0.5
    return celular(laco(normal(sopro) + normal(assobio) * 0.4 + normal(folhas) * 0.5), 0.2)


def submerso(dur=5.5):
    """Debaixo d'água: tudo abafado (passa-baixa em ~900 Hz), um pulsar lento e bolhas subindo."""
    fundo = filtro(ruido(dur + 1, "rosa"), "lp", 900, 2) * (0.7 + 0.3 * suave(dur + 1, 0.25, 0.8))
    bolhas = np.zeros(int((dur + 1) * SR))
    for _ in range(int(dur * 5)):
        i = rng.integers(0, len(bolhas) - 6000)
        bolhas[i:i + 4000] += bolha(rng.uniform(400, 1100), 4000) * rng.uniform(0.2, 0.6)
    return celular(laco(normal(fundo) + normal(bolhas) * 0.7), 0.18)


def bolha(f0, n):
    t = np.arange(n) / SR
    f = f0 * (1 + 2.5 * t / (n / SR))          # o tom sobe enquanto a bolha cresce
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 30)


def trovao(dur=5.5):
    t = t_(dur)
    estalo = filtro(ruido(dur), "hp", 900) * np.exp(-t * 10)
    ronco = filtro(ruido(dur, "rosa"), "bp", [150, 900], 2) * (np.exp(-t * 0.6) * (1 - np.exp(-t * 6)))
    ronco *= 0.5 + 0.5 * suave(dur, 3, 0.95) ** 2               # o rolar do trovão
    estrondo = np.tanh(filtro(ruido(dur, "marrom"), "lp", 300) * 6) * np.exp(-t * 0.9)   # distorcido: o grave vira harmônicos
    return celular(normal(estalo) * 0.8 + normal(ronco) + normal(filtro(estrondo, "hp", 150)) * 0.6, 0.28)


def bolhas_som(dur=1.2):
    x = np.zeros(int(dur * SR))
    for k in range(9):
        i = int(rng.uniform(0, dur - 0.15) * SR)
        x[i:i + 5000] += bolha(rng.uniform(300, 800), 5000) * rng.uniform(0.4, 1)
    return normal(x, 0.8)


def zumbido(dur=3):
    """As Mariposas-lança em enxame: muitas asas, cada uma num tom, subindo e descendo."""
    t = t_(dur)
    x = np.zeros_like(t)
    for k in range(14):
        f = rng.uniform(150, 260)
        ph = rng.uniform(0, 2 * np.pi)
        vib = 1 + 0.03 * np.sin(2 * np.pi * 2 * k / dur * t + ph)     # vibrato que fecha o laço
        onda = np.sign(np.sin(2 * np.pi * np.round(f * dur) / dur * vib * t + ph)) * 0.5 + np.sin(2 * np.pi * np.round(2 * f * dur) / dur * t)
        x += onda * (0.6 + 0.4 * np.sin(2 * np.pi * (k % 3 + 1) / dur * t + ph))
    return normal(filtro(x, "lp", 2500), 0.6)


# ----------------------------------------------------------------------------- Rafael e os bichos
def mordida(dur=0.55):
    t = t_(dur)
    estalo = filtro(ruido(dur), "bp", [1800, 6000]) * env(dur, 0.003, 0.08) * 1.6
    tranco = np.sin(2 * np.pi * np.cumsum(120 * np.exp(-t * 6) + 40) / SR) * env(dur, 0.005, 0.18)
    lasca = np.zeros_like(t)
    for _ in range(5):                         # a carapaça quebrando em lascas
        i = int(rng.uniform(0.02, 0.25) * SR)
        lasca[i:i + 600] += rng.standard_normal(600) * np.exp(-np.arange(600) / 120) * 0.5
    return normal(estalo + tranco * 0.8 + filtro(lasca, "hp", 2000), 0.95)


def respiro(dur=1.1):
    t = t_(dur)
    sopro = filtro(ruido(dur), "bp", [300, 2200]) * (np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.5)
    borrifo = filtro(ruido(dur), "hp", 3000) * env(dur, 0.01, 0.15) * 0.5
    return normal(sopro + borrifo, 0.7)


def chamado_chul(dur=4.8):
    """A titã: um gemido longo, como o de uma baleia: fundamental grave, mas com formantes entre 300 e 1200 Hz,
    que o celular toca; sobe, desce e treme na garganta."""
    t = t_(dur)
    f = 85 + 30 * np.sin(np.pi * t / dur) - 15 * (t / dur)
    fase = 2 * np.cumsum(np.pi * f) / SR
    voz = sum(np.sin(fase * h) / h ** 0.7 for h in range(1, 16))
    voz *= 1 + 0.3 * np.sin(2 * np.pi * 6.5 * t)
    formante = filtro(voz, "bp", [300, 700], 2) + 0.6 * filtro(voz, "bp", [800, 1300], 2)
    e = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.7
    return celular(formante * e + filtro(ruido(dur), "bp", [200, 800]) * e * 0.08, 0.25)


def rosnado(dur=1.3, f0=90):
    """Tambor-mordedora (e o Glorm, mais grave): rosnado áspero e um sibilo de ar."""
    t = t_(dur)
    f = f0 * (1 + 0.15 * np.sin(2 * np.pi * 3 * t))
    fase = 2 * np.pi * np.cumsum(f) / SR
    voz = signal.sawtooth(fase) * (1 + 0.5 * rng.standard_normal(len(t)) * 0.3)
    voz = filtro(voz, "bp", [80, 1400])
    sibilo = filtro(ruido(dur), "bp", [2000, 6000]) * 0.35
    return normal((voz + sibilo) * env(dur, 0.06, dur * 0.7), 0.9)


def main():
    sons = {
        "chuva": chuva(), "vento": vento(), "submerso": submerso(), "trovao": trovao(), "bolhas": bolhas_som(),
        "zumbido": zumbido(), "mordida": mordida(), "respiro": respiro(), "chul": chamado_chul(), "rosnado": rosnado(),
    }
    for nome, x in sons.items():
        salvar(nome, x)


if __name__ == "__main__":
    main()
