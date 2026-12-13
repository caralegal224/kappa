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
BOLHA = hexrgb("#c9dde0")
BOLHA_BRILHO = hexrgb("#f2fbfb")
SEDA = hexrgb("#e4e2d6")
CORPO = hexrgb("#7c8a4e")
CORPO_ESC = hexrgb("#4d5a33")
VENTRE = hexrgb("#b8b27a")
CABECA = hexrgb("#3a2a1c")
PELO = hexrgb("#e6e2d0")

R_SINO = 0.24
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
        ds.append(np.sqrt(q ** 2 + anel ** 2) - 0.0045 * (1 + 0.5 * rA(P)))
    for h in (0.07, 0.15):
        r = np.sqrt(max(R_SINO ** 2 - (h / 0.95) ** 2, 1e-4)) + 0.008
        ds.append(np.sqrt((np.sqrt(P[..., 0] ** 2 + P[..., 2] ** 2) - r) ** 2 + (P[..., 1] - h) ** 2) - 0.0045)
    # fios de amarração, do rebordo até o leito
    for k in range(7):
        a = k / 7 * 2 * np.pi + 0.3
        b = np.array([np.cos(a) * R_SINO, 0.02, np.sin(a) * R_SINO])
        e = np.array([np.cos(a) * (R_SINO + 0.13), -0.03, np.sin(a) * (R_SINO + 0.13)])
        ds.append(capsule(P, b, e, 0.007, 0.004))
    d = ds[0]
    for x in ds[1:]:
        d = np.minimum(d, x)
    d = np.where(P[..., 1] < -0.04, np.maximum(d, -P[..., 1] - 0.04), d)
    return d


def cor_seda(v, n):
    return mistura(SEDA, BOLHA_BRILHO, 0.25 + 0.3 * rA(v))


def sdf_lagarta(P):
    """Lagarta de ~25 cm: segmentos, cabeça escura, falsas patas, e o abdômen de penugem rígida."""
    ds = []
    for k in range(9):
        z = 0.1 - k * 0.028
        r = 0.026 * (1 - 0.35 * max(0, k - 5) / 3) * (1.0 if k else 0.85)
        ds.append(sphere(P, (0, 0.002 * np.sin(k), z), r))
    d = union(ds, 0.012)
    d = smin(d, sphere(P, (0, 0.004, 0.125), 0.02), 0.006)                     # cabeça
    for k in range(3, 9, 1):                                                   # falsas patas
        z = 0.1 - k * 0.028
        for sx in (-1, 1):
            d = smin(d, capsule(P, (sx * 0.012, -0.015, z), (sx * 0.02, -0.03, z), 0.006, 0.004), 0.004)
    # penugem: cerdas curtas no dorso e nos lados do abdômen (prendem o ar)
    for k in range(4, 9):
        z = 0.1 - k * 0.028
        for j in range(7):
            a = -0.2 + j / 6 * (np.pi + 0.4)
            dir_ = np.array([np.cos(a), np.sin(a), 0])
            b = np.array([0, 0.002, z]) + dir_ * 0.02
            d = smin(d, capsule(P, b, b + dir_ * 0.018 + (0, 0, -0.006), 0.003, 0.0015), 0.002)
    return d + 0.0015 * rC(P)


def cor_lagarta(v, n):
    z = v[:, 2]
    c = mistura(CORPO, CORPO_ESC, 0.3 + 0.4 * (np.sin(z * 225) > 0.6))        # anéis dos segmentos
    c = mistura(c, VENTRE, np.clip(-n[:, 1], 0, 1) * 0.7)
    c = np.where((z > 0.11)[:, None], CABECA, c)
    peludo = (z < -0.005) & (np.linalg.norm(v[:, :2], axis=1) > 0.024)
    return np.where(peludo[:, None], mistura(PELO, BOLHA_BRILHO, 0.3), c)


def main():
    partes = {}
    partes["Sino"] = pintar(esculpir(sdf_sino, (-0.3, -0.02, -0.3), (0.3, 0.27, 0.3), 0.006, 2500), cor_sino)
    partes["Seda"] = pintar(esculpir(sdf_seda, (-0.42, -0.05, -0.42), (0.42, 0.28, 0.42), 0.003, 3500), cor_seda)
    partes["Lagarta"] = pintar(esculpir(sdf_lagarta, (-0.07, -0.06, -0.16), (0.07, 0.06, 0.17), 0.0018, 3500), cor_lagarta)
    tris = exportar(partes, os.path.join(SAIDA, "lagarta.glb"))
    exportar(partes, os.path.join(SAIDA, "lagarta_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/lagarta.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}), tris={len(m.faces)}")


if __name__ == "__main__":
    main()
