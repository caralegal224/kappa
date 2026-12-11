"""Gera o modelo 3D do Blundrith (Siphonopodus baleii) em segmentos, para andar como um trem.

Referências: Dossiê de Kappa (Episódio VII). Descendente dos Triops, "parecido com uma centopeia",
5,5 m da cabeça à cauda, detritívoro (paralelo: a Arthropleura do Carbonífero). Placas dorsais
largas e claras, com triângulos rosados e borda alaranjada, pontas laterais; muitas pernas
alaranjadas; escudo da cabeça em meia-lua com dois olhos amarelados; brânquias externas (que na
floração só excretam toxinas); a ponta da cauda é afiada e dela sai um tubo respiratório entre dois
espinhos, que rasga o tapete e respira o ar (pulmões foliáceos).

Unidades em metros, frente para +Z, Y para cima, pernas no chão (y = 0).
Peças: Cabeca, Seg01..Seg14 (placa, corpo e brânquias de cada segmento), Pernas01..Pernas14 (o par de
pernas de cada segmento), Cauda (ponta afiada e espinhos), Sifao (o tubo respiratório, deitado; o
jogo o ergue). O segmento i tem o centro em z = Z0 - i * PASSO.
Rode:  python modelos/gerar_blundrith.py  ->  modelos/saida/blundrith.glb (web) e blundrith_roblox.glb
"""
import os
import sys

import numpy as np
import trimesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar,
                      smax, smin, sphere, union)
from gerar_soberana import Malha, tubo

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

NSEG = 14
PASSO = 0.36
Z0 = 2.2                     # centro do primeiro segmento
ALT = 0.42                   # altura do centro do corpo
rA = Ruido(seed=101, scale=9.0)
rC = Ruido(seed=103, scale=40.0)

PLACA = hexrgb("#d9c9c0")
PLACA_ESC = hexrgb("#9e8f88")
ROSA = hexrgb("#d9868c")
BORDA = hexrgb("#e08a40")
CORPO = hexrgb("#6e5e58")
PERNA = hexrgb("#cf7f3a")
PERNA_ESC = hexrgb("#7a4422")
GUELRA = hexrgb("#e07a9a")
OLHO = hexrgb("#f0b43a")


def largura(i):
    f = i / (NSEG - 1)
    return 0.95 + 0.25 * np.sin(np.pi * min(1.0, f * 1.25)) - 0.55 * max(0.0, f - 0.7) / 0.3


def zc(i):
    return Z0 - i * PASSO


def sdf_seg(i):
    w = largura(i)
    z0 = zc(i)
    def f(P):
        x, y, z = P[..., 0], P[..., 1], P[..., 2]
        d = flat(lambda q: ellipsoid(q, (0, ALT + 0.08, z0 + 0.04), (w * 0.5, 0.2, 0.24)), P, (0, ALT, z0), (1, 0.65, 1))  # placa dorsal
        d = smax(d, -(y - (ALT - 0.02)), 0.04)
        for sx in (-1, 1):                                                         # ponta lateral, voltada para trás
            d = smin(d, capsule(P, (sx * w * 0.36, ALT + 0.04, z0 + 0.05), (sx * w * 0.6, ALT, z0 - 0.12), 0.07, 0.012), 0.05)
        d = smin(d, ellipsoid(P, (0, ALT - 0.05, z0), (w * 0.34, 0.15, 0.21)), 0.06)          # corpo sob a placa
        d = smin(d, capsule(P, (0, ALT + 0.2, z0 + 0.12), (0, ALT + 0.21, z0 - 0.12), 0.025), 0.03)   # quilha
        for sx in (-1, 1):                                                         # brânquias externas (tufos)
            for k in range(3):
                c = (sx * w * 0.38, ALT - 0.12, z0 - 0.08 + k * 0.08)
                d = smin(d, sphere(P, c, 0.035), 0.02)
        return d + 0.006 * rA(P) + 0.002 * rC(P)
    return f


def cor_seg(i):
    w = largura(i)
    z0 = zc(i)
    def f(v, n):
        x, y, z = v[:, 0], v[:, 1], v[:, 2]
        c = mistura(PLACA, PLACA_ESC, 0.2 + 0.4 * rA(v * 1.5))
        tri = (np.abs(x) < 0.25 * (1 - (z0 + 0.2 - z) / 0.45) * w) & (z < z0 + 0.2) & (n[:, 1] > 0.5)   # triângulo rosado
        c = np.where(tri[:, None], mistura(c, ROSA, 0.75), c)
        borda = (z < z0 - 0.13) & (n[:, 1] > 0.2)
        c = np.where(borda[:, None], mistura(c, BORDA, 0.65), c)
        c = np.where((np.abs(x) > w * 0.46)[:, None], mistura(c, BORDA, 0.5), c)
        c = np.where((y < ALT - 0.06)[:, None], mistura(CORPO, PLACA_ESC, 0.3), c)
        guelra = (y < ALT - 0.06) & (np.abs(x) > w * 0.3)
        return np.where(guelra[:, None], GUELRA, c)
    return f


def pernas(i):
    M = Malha()
    w = largura(i)
    z0 = zc(i)
    for sx in (-1, 1):
        a = np.array([sx * w * 0.28, ALT - 0.12, z0])
        joelho = np.array([sx * (w * 0.5 + 0.12), ALT + 0.02, z0 + 0.02])
        pe = np.array([sx * (w * 0.55 + 0.2), 0.0, z0 - 0.02])
        tubo(M, [a, (a + joelho) / 2, joelho], [0.04, 0.035, 0.03], lambda tt, aa, p: mistura(PERNA, PERNA_ESC, 0.2 * tt), lados=6)
        tubo(M, [joelho, (joelho + pe) / 2, pe], [0.03, 0.022, 0.01], lambda tt, aa, p: mistura(PERNA, PERNA_ESC, 0.3 + 0.5 * tt), lados=6)
    return M.trimesh()


ZH = Z0 + 0.42
OLHOS = [np.array([sx * 0.26, ALT + 0.12, ZH + 0.12]) for sx in (-1, 1)]


def sdf_cabeca(P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    d = flat(lambda q: ellipsoid(q, (0, ALT + 0.04, ZH), (0.6, 0.18, 0.3)), P, (0, ALT, ZH), (1, 0.7, 1))   # escudo em meia-lua
    d = smax(d, -ellipsoid(P, (0, ALT, ZH - 0.32), (0.42, 0.5, 0.22)), 0.04)                               # a "lua" recortada atrás
    for sx in (-1, 1):
        d = smin(d, capsule(P, (sx * 0.5, ALT, ZH - 0.05), (sx * 0.62, ALT - 0.04, ZH - 0.3), 0.06, 0.01), 0.05)   # chifres do escudo
        d = smin(d, capsule(P, (sx * 0.08, ALT - 0.08, ZH + 0.25), (sx * 0.2, ALT - 0.1, ZH + 0.5), 0.02, 0.008), 0.01)   # antenas curtas
        d = smin(d, capsule(P, (sx * 0.05, ALT - 0.12, ZH + 0.22), (sx * 0.02, ALT - 0.18, ZH + 0.34), 0.03, 0.012), 0.015)  # mandíbulas
    d = smin(d, ellipsoid(P, (0, ALT - 0.06, ZH - 0.05), (0.3, 0.14, 0.26)), 0.05)
    for o in OLHOS:
        d = smin(d, sphere(P, o, 0.05), 0.01)
    return d + 0.005 * rA(P) + 0.002 * rC(P)


def cor_cabeca(v, n):
    c = mistura(PLACA, PLACA_ESC, 0.2 + 0.4 * rA(v * 1.5))
    r = np.hypot(v[:, 0] / 0.6, (v[:, 2] - ZH) / 0.3)
    c = np.where((r > 0.85)[:, None] & (n[:, 1] > 0.0)[:, None], mistura(c, BORDA, 0.7), c)
    c = np.where((v[:, 1] < ALT - 0.06)[:, None], mistura(CORPO, PERNA, 0.3), c)
    for o in OLHOS:
        c = np.where((np.linalg.norm(v - o, axis=1) < 0.055)[:, None], OLHO, c)
    return c


ZT = zc(NSEG - 1) - 0.3      # centro da ponta da cauda
SIF_BASE = np.array([0.0, ALT + 0.05, ZT - 0.1])


def sdf_cauda(P):
    d = capsule(P, (0, ALT, ZT + 0.22), (0, ALT - 0.02, ZT - 0.45), 0.2, 0.03)          # ponta afiada
    for sx in (-1, 1):
        d = smin(d, capsule(P, (sx * 0.08, ALT + 0.05, ZT - 0.05), (sx * 0.12, ALT + 0.45, ZT - 0.2), 0.04, 0.005), 0.03)   # espinhos
    d -= 0.008 * np.abs(np.sin(P[..., 2] * 40)) * (P[..., 2] < ZT)
    return d + 0.004 * rA(P)


def cor_cauda(v, n):
    c = mistura(PLACA, PLACA_ESC, 0.3 + 0.3 * rA(v * 2))
    return np.where((v[:, 1] > ALT + 0.15)[:, None], mistura(c, PLACA_ESC, 0.5), c)


def sifao():
    """Tubo respiratório, deitado para trás ao longo da cauda (o jogo o ergue na floração)."""
    M = Malha()
    pts = [SIF_BASE, SIF_BASE + np.array([0, 0.02, -0.4]), SIF_BASE + np.array([0, 0.03, -0.8]), SIF_BASE + np.array([0, 0.04, -1.15])]
    tubo(M, pts, [0.06, 0.055, 0.05, 0.055], lambda tt, a, p: mistura(hexrgb("#8a7a78"), hexrgb("#5e524f"), 0.3 * (np.abs(np.sin(a * 3)) < 0.3) + 0.3 * tt), lados=10)
    return M.trimesh()


def main():
    partes = {}
    print("cabeça…")
    partes["Cabeca"] = pintar(esculpir(sdf_cabeca, (-0.8, 0.0, ZH - 0.5), (0.8, ALT + 0.35, ZH + 0.65), 0.012, 5000), cor_cabeca)
    for i in range(NSEG):
        w = largura(i)
        lo = (-w * 0.75, 0.05, zc(i) - 0.32)
        hi = (w * 0.75, ALT + 0.35, zc(i) + 0.32)
        partes[f"Seg{i + 1:02d}"] = pintar(esculpir(sdf_seg(i), lo, hi, 0.012, 1900), cor_seg(i))
        partes[f"Pernas{i + 1:02d}"] = pernas(i)
    print("cauda e sifão…")
    partes["Cauda"] = pintar(esculpir(sdf_cauda, (-0.35, 0.05, ZT - 0.6), (0.35, ALT + 0.6, ZT + 0.35), 0.01, 2500), cor_cauda)
    partes["Sifao"] = sifao()
    tris = exportar(partes, os.path.join(SAIDA, "blundrith.glb"))
    exportar(partes, os.path.join(SAIDA, "blundrith_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/blundrith.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}),")


if __name__ == "__main__":
    main()
