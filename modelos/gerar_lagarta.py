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
CORPO = hexrgb("#7c8a4e")
CORPO_ESC = hexrgb("#4d5a33")
VENTRE = hexrgb("#b8b27a")
CABECA = hexrgb("#3a2a1c")
PELO = hexrgb("#e6e2d0")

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
    """O corpo é levemente curvo (em S), como uma lagarta parada: desloca x e y ao longo do comprimento."""
    return 0.012 * np.sin(z * 18), 0.008 * np.cos(z * 14)


def sdf_lagarta(P):
    """Lagarta de ~32 cm: 11 segmentos com constrições, cabeça com mandíbulas, três pares de patas verdadeiras
    e as falsas patas; o abdômen leva uma camada de ar prateada presa na penugem (o "plastrão")."""
    ds = []
    for k in range(11):
        z = 0.13 - k * 0.027
        ox, oy = eixo_lagarta(z)
        r = 0.028 * (0.8 if k == 0 else 1.0) * (1 - 0.45 * max(0, k - 7) / 3)
        ds.append(ellipsoid(P, (ox, oy, z), (r, r * 0.92, 0.017)))
    d = union(ds, 0.008)
    hx, hy = eixo_lagarta(0.16)
    d = smin(d, ellipsoid(P, (hx, hy + 0.004, 0.158), (0.022, 0.02, 0.019)), 0.006)          # cabeça
    for sx in (-1, 1):                                                                     # mandíbulas
        d = smin(d, capsule(P, (hx + sx * 0.009, hy - 0.008, 0.17), (hx + sx * 0.004, hy - 0.012, 0.182), 0.004, 0.002), 0.002)
    for k in range(1, 4):                                                                  # patas verdadeiras
        z = 0.13 - k * 0.027
        ox, oy = eixo_lagarta(z)
        for sx in (-1, 1):
            d = smin(d, capsule(P, (ox + sx * 0.015, oy - 0.018, z), (ox + sx * 0.024, oy - 0.034, z + 0.006), 0.004, 0.0025), 0.003)
    for k in (5, 6, 7, 8, 10):                                                            # falsas patas
        z = 0.13 - k * 0.027
        ox, oy = eixo_lagarta(z)
        for sx in (-1, 1):
            d = smin(d, capsule(P, (ox + sx * 0.013, oy - 0.018, z), (ox + sx * 0.017, oy - 0.032, z), 0.0065, 0.005), 0.004)
    # a camada de ar presa na penugem do abdômen: uma bolha achatada colada ao corpo
    d = smin(d, ellipsoid(P, (0, 0.008, -0.085), (0.031, 0.026, 0.085)), 0.008)
    # cerdas que sobram para fora do ar, no dorso
    for k in range(1, 11, 2):
        z = 0.13 - k * 0.027
        ox, oy = eixo_lagarta(z)
        for j in (-1, 0, 1):
            b = np.array([ox + j * 0.012, oy + 0.024, z])
            d = smin(d, capsule(P, b, b + (j * 0.01, 0.016, -0.004), 0.0022, 0.001), 0.0015)
    return d + 0.001 * rC(P)


def cor_lagarta(v, n):
    z = v[:, 2]
    c = mistura(CORPO, CORPO_ESC, 0.25 + 0.5 * (np.abs(np.sin(z * np.pi / 0.027)) < 0.25))      # anéis
    faixa = np.abs(v[:, 0] - eixo_lagarta(z)[0]) < 0.006                                     # faixa escura no dorso
    c = np.where((faixa & (n[:, 1] > 0.6))[:, None], CORPO_ESC, c)
    c = mistura(c, VENTRE, np.clip(-n[:, 1], 0, 1) * 0.7)
    c = np.where((z > 0.142)[:, None], mistura(CABECA, hexrgb("#5a4530"), 0.3 * np.clip(n[:, 1], 0, 1)), c)
    # o ar preso: prateado e brilhante por cima do abdômen
    ar = ((v[:, 0] / 0.031) ** 2 + ((v[:, 1] - 0.008) / 0.026) ** 2 + ((z + 0.085) / 0.085) ** 2) < 1.06
    prata = mistura(hexrgb("#9fb4b8"), BOLHA_BRILHO, 0.2 + 0.7 * np.clip(n[:, 1], 0, 1) ** 2)
    return np.where((ar & (n[:, 1] > 0.1))[:, None], mistura(c, prata, 0.85), c)


def main():
    partes = {}
    partes["Sino"] = pintar(esculpir(sdf_sino, (-0.38, -0.02, -0.38), (0.38, 0.35, 0.38), 0.007, 2500), cor_sino)
    partes["Seda"] = pintar(esculpir(sdf_seda, (-0.52, -0.06, -0.52), (0.52, 0.36, 0.52), 0.004, 4000), cor_seda)
    partes["Lagarta"] = pintar(esculpir(sdf_lagarta, (-0.07, -0.06, -0.22), (0.07, 0.07, 0.2), 0.0016, 4500), cor_lagarta)
    tris = exportar(partes, os.path.join(SAIDA, "lagarta.glb"))
    exportar(partes, os.path.join(SAIDA, "lagarta_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/lagarta.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}), tris={len(m.faces)}")


if __name__ == "__main__":
    main()
