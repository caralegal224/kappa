"""Gera o modelo 3D da Lagarta-Larva-de-Bolha (Aquaedomus kaiseri) e do seu sino de mergulho.

Referências: Dossiê de Kappa (Episódio VI). Minúsculas lagartas aquáticas que mergulham quando Rafael
aparece. Tecem sinos de mergulho de seda no leito do rio e os enchem com ar da superfície, preso na
penugem rígida do abdômen; é lá que vivem (como a aranha-d'água, Argyroneta aquatica, e as lagartas
aquáticas das mariposas Acentropinae). Descendem das lagartas eternas.

No jogo ficam maiores que a escala real (a lagarta tem ~25 cm), para que se vejam ao lado do Rafael.
Unidades em metros, frente para +Z, Y para cima; o sino fica com a borda no chão (y = 0).
Peças: Sino (a bolha de ar, prateada; o jogo a deixa translúcida), Seda (a trama e os fios que
prendem o sino ao leito) e Lagarta (com a origem no meio do corpo, para nadar solta).
Rode:  python modelos/gerar_lagarta.py  ->  modelos/saida/lagarta.glb (web) e lagarta_roblox.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, hexrgb, mistura, pintar, smax, smin,
                      sphere, union)

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

rA, rC = Ruido(seed=301, scale=14.0), Ruido(seed=302, scale=60.0)
BOLHA = hexrgb("#d6e8ea")
BOLHA_BRILHO = hexrgb("#f2fbfb")
SEDA = hexrgb("#e4e2d6")
CORPO_NEGRO = hexrgb("#1c1712")
CORPO_MARROM = hexrgb("#3b2e22")
CABECA = hexrgb("#2e2016")
AR_AMARELO = hexrgb("#f1e46a")
AR_BRANCO = hexrgb("#fbf6d6")

R_SINO = 0.32
LAGARTA_Z = np.array([0.0, 0.0, 0.0])


def sdf_sino(P):
    """Bolha em forma de sino: domo um pouco achatado, aberto embaixo."""
    d = ellipsoid(P, (0, 0.0, 0), (R_SINO, R_SINO * 0.95, R_SINO))
    d = smax(d, -P[..., 1] + 0.01, 0.02)                                       # corta a metade de baixo
    return d + 0.004 * rA(P * 2)


def cor_sino(v, n):
    brilho = np.clip(n[:, 1] * 0.8 + n[:, 0] * 0.3, 0, 1)
    return mistura(BOLHA, BOLHA_BRILHO, brilho ** 2)


def sdf_seda(P):
    ds = []
    # a trama de seda sobre o domo: anéis e meridianos finos, um pouco por fora da bolha
    for k in range(6):
        a = k / 6 * np.pi
        c, s = np.cos(a), np.sin(a)
        q = P[..., 0] * s - P[..., 2] * c                                      # distância ao plano do meridiano
        anel = np.abs(np.sqrt(P[..., 0] ** 2 + P[..., 1] ** 2 / 0.9 + P[..., 2] ** 2) - R_SINO - 0.008)
        ds.append(np.sqrt(q ** 2 + anel ** 2) - 0.0065 * (1 + 0.3 * rA(P)))
    for h in (0.07, 0.15):
        r = np.sqrt(max(R_SINO ** 2 - (h / 0.95) ** 2, 1e-4)) + 0.008
        ds.append(np.sqrt((np.sqrt(P[..., 0] ** 2 + P[..., 2] ** 2) - r) ** 2 + (P[..., 1] - h) ** 2) - 0.0065)
    # fios de amarração, do rebordo até o leito
    for k in range(7):
        a = k / 7 * 2 * np.pi + 0.3
        b = np.array([np.cos(a) * R_SINO, 0.02, np.sin(a) * R_SINO])
        e = np.array([np.cos(a) * (R_SINO + 0.13), -0.03, np.sin(a) * (R_SINO + 0.13)])
        ds.append(capsule(P, b, e, 0.009, 0.006))
    d = ds[0]
    for x in ds[1:]:
        d = np.minimum(d, x)
    for k in range(9):                                       # pedrinhas e detritos presos na seda
        a = k / 9 * 2 * np.pi + 0.5 * np.sin(k * 3.1)
        r = R_SINO + 0.02 + 0.03 * np.sin(k * 1.7)
        c = (np.cos(a) * r, 0.015 + 0.01 * (k % 3), np.sin(a) * r)
        d = np.minimum(d, ellipsoid(P, c, (0.022 + 0.008 * (k % 2), 0.014, 0.018)))
    d = np.where(P[..., 1] < -0.04, np.maximum(d, -P[..., 1] - 0.04), d)
    return d


def cor_seda(v, n):
    c = mistura(SEDA, BOLHA_BRILHO, 0.25 + 0.3 * rA(v))
    pedra = (v[:, 1] < 0.04) & (np.linalg.norm(v[:, [0, 2]], axis=1) > R_SINO - 0.01)
    return np.where(pedra[:, None], mistura(hexrgb("#5e574a"), hexrgb("#8a8270"), 0.5 + 0.5 * rA(v * 3)), c)


def eixo_lagarta(z):
    """O corpo é levemente curvo (em S), como uma lagarta nadando: desloca x e y ao longo do comprimento."""
    return 0.01 * np.sin(z * 16), 0.006 * np.cos(z * 12)


# Como na ilustração do dossiê: corpo esguio quase negro, em fuso (mais largo atrás da cabeça e afinando até
# a cauda), cabeça redonda marrom-escura; dos dois lados, uma franja larga de cerdas longas que prende o ar e
# brilha amarelo-esbranquiçada; a franja dá à lagarta o contorno de uma folha; na cauda, dois tufos pontudos.
Z_CAB, Z_CAUDA = 0.155, -0.19


def raio_corpo(z):
    t = np.clip((Z_CAB - z) / (Z_CAB - Z_CAUDA), 0, 1)                  # 0 na cabeça, 1 na cauda
    return 0.006 + 0.022 * np.sin(np.pi * np.clip(t * 0.9 + 0.12, 0, 1)) ** 0.8 * (1 - 0.55 * t)


def largura_franja(z):
    t = np.clip((Z_CAB - z) / (Z_CAB - Z_CAUDA), 0, 1)
    return 0.004 + 0.064 * np.sin(np.pi * np.clip(t * 0.95 + 0.03, 0, 1)) ** 0.7 * (1 - 0.25 * t)


def sdf_lagarta(P):
    """Lagarta de ~34 cm: 12 segmentos, cabeça, três pares de patas; franja lateral de cerdas e tufos na cauda."""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    ox, oy = eixo_lagarta(z)
    q = np.stack([x - ox, y - oy], -1)
    zc = np.clip(z, Z_CAUDA, Z_CAB - 0.01)
    r = raio_corpo(zc) * (1 - 0.06 * (np.abs(np.sin((z - Z_CAB) * np.pi / 0.028)) < 0.3))   # constrições
    # corpo: secção um pouco achatada, em fuso
    dc = np.sqrt((q[..., 0]) ** 2 + (q[..., 1] / 0.82) ** 2) - r
    dc = np.maximum(dc, np.maximum(z - Z_CAB + 0.005, Z_CAUDA - z))
    d = dc
    # cabeça
    hx, hy = eixo_lagarta(Z_CAB)
    d = smin(d, ellipsoid(P, (hx, hy + 0.002, Z_CAB + 0.004), (0.021, 0.019, 0.02)), 0.006)
    for sx in (-1, 1):                                                                       # mandíbulas
        d = smin(d, capsule(P, (hx + sx * 0.008, hy - 0.009, Z_CAB + 0.016), (hx + sx * 0.004, hy - 0.012, Z_CAB + 0.026), 0.0035, 0.002), 0.002)
    for k in range(1, 4):                                                                    # patas verdadeiras
        zk = Z_CAB - 0.012 - k * 0.022
        ax, ay = eixo_lagarta(zk)
        for sx in (-1, 1):
            d = smin(d, capsule(P, (ax + sx * 0.012, ay - 0.014, zk), (ax + sx * 0.02, ay - 0.026, zk + 0.006), 0.0035, 0.002), 0.003)
    # franja de cerdas: uma lâmina fina dos dois lados, com a borda franjada (pontas de cerdas a cada ~9 mm)
    w = largura_franja(zc)
    serr = 0.01 * np.abs(np.sin(z * np.pi / 0.009 + 0.7 * np.sign(x)))
    lat = np.abs(q[..., 0]) - (w - serr)
    dl = np.maximum(lat, np.abs(q[..., 1] - 0.004 * (np.abs(q[..., 0]) / 0.05)) - 0.0028)  # sobe um pouco para fora
    dl = np.maximum(dl, np.maximum(z - (Z_CAB - 0.03), Z_CAUDA - 0.01 - z))
    d = smin(d, dl, 0.004)
    # cerdas soltas no dorso, inclinadas para trás
    for k in range(10):
        zk = Z_CAB - 0.04 - k * 0.028
        ax, ay = eixo_lagarta(zk)
        rk = float(raio_corpo(np.array(zk)))
        for j in (-1, 1):
            b = np.array([ax + j * rk * 0.5, ay + rk * 0.7, zk])
            d = smin(d, capsule(P, b, b + (j * 0.012, 0.014, -0.02), 0.0016, 0.0008), 0.0012)
    # tufos da cauda: dois feixes pontudos que abrem em V
    cx, cy = eixo_lagarta(Z_CAUDA)
    for sx in (-1, 1):
        b = np.array([cx, cy, Z_CAUDA + 0.012])
        d = smin(d, capsule(P, b, b + (sx * 0.022, 0.006, -0.055), 0.006, 0.0008), 0.004)
    return d + 0.0008 * rC(P)


def cor_lagarta(v, n):
    z = v[:, 2]
    ox, oy = eixo_lagarta(z)
    lat = np.abs(v[:, 0] - ox)
    rc = raio_corpo(np.clip(z, Z_CAUDA, Z_CAB))
    # corpo quase negro, com estrias finas mais claras (as cerdas deitadas sobre o dorso)
    estria = (np.abs(np.sin(lat * 900 + z * 40)) > 0.93)
    c = mistura(CORPO_NEGRO, CORPO_MARROM, 0.25 + 0.35 * rA(v * 2))
    c = np.where(estria[:, None], mistura(c, hexrgb("#8c8660"), 0.55), c)
    # franja: amarelo-esbranquiçada e luminosa na borda (o ar preso), esverdeada junto ao corpo
    f = np.clip((lat - rc * 0.9) / (largura_franja(z) - rc * 0.9 + 1e-4), 0, 1)
    franja = mistura(hexrgb("#5d6a3c"), mistura(AR_AMARELO, AR_BRANCO, 0.4 + 0.4 * rA(v * 4)), np.clip(f * 2.2, 0, 1))
    c = np.where((lat > rc * 0.95)[:, None] & (z > Z_CAUDA - 0.005)[:, None], franja, c)
    # tufos da cauda: escuros na base, claros na ponta
    cauda = z < Z_CAUDA - 0.005
    c = np.where(cauda[:, None], mistura(CORPO_MARROM, AR_AMARELO, np.clip((Z_CAUDA - z) / 0.05, 0, 1)), c)
    # cabeça: marrom-escura e lisa, mais clara na frente
    cab = z > Z_CAB - 0.016
    c = np.where(cab[:, None], mistura(CABECA, hexrgb("#9a7a58"), np.clip((z - Z_CAB) / 0.024, 0, 1) ** 1.5 * 0.8), c)
    return c


def main():
    partes = {}
    partes["Sino"] = pintar(esculpir(sdf_sino, (-0.38, -0.02, -0.38), (0.38, 0.35, 0.38), 0.007, 2500), cor_sino)
    partes["Seda"] = pintar(esculpir(sdf_seda, (-0.52, -0.06, -0.52), (0.52, 0.36, 0.52), 0.004, 4000), cor_seda)
    partes["Lagarta"] = pintar(esculpir(sdf_lagarta, (-0.09, -0.045, -0.26), (0.09, 0.045, 0.2), 0.0014, 6000), cor_lagarta)
    tris = exportar(partes, os.path.join(SAIDA, "lagarta.glb"))
    exportar(partes, os.path.join(SAIDA, "lagarta_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/lagarta.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}), tris={len(m.faces)}")


if __name__ == "__main__":
    main()
