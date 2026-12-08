"""Gera o modelo 3D da Gulmar (Diurostrum purtredinis) em peças animáveis.

Referências: lâminas do Dossiê de Kappa (Episódios V e VI): carapaça larga, achatada e lisa, verde
como uma folha (imita as folhas do Lírio-Lança e da Soberana), com manchas alaranjadas na borda;
pescoço longo e flexível; cabeça alongada com bico longo e recurvado para baixo, como o de um
urubu, que entra nas carcaças blindadas; olho amarelo; nadadeiras largas com garras.
Cerca de 1,5 m de comprimento.

Unidades em metros, frente para +Z, Y para cima. Origem no centro do corpo.
Peças: Corpo, Pescoco, Cabeca, Mandibula e quatro nadadeiras.
Rode:  python modelos/gerar_gulmar.py  ->  modelos/saida/gulmar.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar,
                      smax, smin, sphere, union)

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

N = np.array([0.0, 0.0, 0.5])       # pivô do pescoço (sai da carapaça)
HD = np.array([0.0, 0.03, 0.86])    # pivô da cabeça (fim do pescoço)
JD = HD + np.array([0.0, -0.04, 0.05])  # pivô da mandíbula
NAD = {"NadadeiraFE": (-1, np.array([-0.42, 0.0, 0.3]), 1.0),
       "NadadeiraFD": (1, np.array([0.42, 0.0, 0.3]), 1.0),
       "NadadeiraTE": (-1, np.array([-0.36, -0.01, -0.42]), 0.62),
       "NadadeiraTD": (1, np.array([0.36, -0.01, -0.42]), 0.62)}

rA, rB = Ruido(seed=21, scale=9.0), Ruido(seed=22, scale=4.0)

FOLHA = hexrgb("#3c6524")
FOLHA_CLARA = hexrgb("#5b8530")
NERVURA = hexrgb("#8aa94a")
MANCHA = hexrgb("#284a1c")
BORDA = hexrgb("#c05a2a")
PLASTRAO = hexrgb("#9d9a62")
PELE = hexrgb("#34522e")
PELE_CLARA = hexrgb("#73905a")
BICO = hexrgb("#2b2a22")
BICO_PONTA = hexrgb("#6b6a52")
OLHO = hexrgb("#e2cf3c")
GARRA = hexrgb("#d8cfac")


# ============================================================================= corpo (carapaça-folha)
def sdf_corpo(P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    d = ellipsoid(P, (0, 0.04, 0), (0.56, 0.13, 0.64))                 # disco achatado
    d = smin(d, ellipsoid(P, (0, 0.01, 0), (0.62, 0.045, 0.69)), 0.05)  # borda fina, como folha
    d = smin(d, ellipsoid(P, (0, -0.04, 0.02), (0.44, 0.08, 0.52)), 0.06)  # plastrão
    # borda levemente ondulada (folha) e nervuras rasas
    d += 0.008 * np.sin(np.arctan2(x, z) * 9) * (np.sqrt((x / 0.62) ** 2 + (z / 0.69) ** 2) > 0.85)
    d += 0.006 * (np.abs(x) < 0.012) * (y > 0.08)                      # nervura central (sulco)
    vein = np.abs(np.sin((z - np.abs(x) * 0.9) * 11))
    d += 0.004 * (vein < 0.08) * (y > 0.09)
    d = smin(d, capsule(P, N + (0, -0.01, -0.05), N + (0, 0.0, 0.06), 0.1, 0.095), 0.05)   # base do pescoço
    d = smin(d, capsule(P, (0, -0.01, -0.58), (0, -0.03, -0.76), 0.06, 0.012), 0.04)     # cauda curta
    for nome, (sx, F, L) in NAD.items():
        d = smin(d, sphere(P, F, 0.09 * L), 0.06)
    return d + 0.003 * rA(P)


def cor_corpo(v, n):
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    c = mistura(FOLHA, FOLHA_CLARA, 0.35 + 0.55 * rB(v))
    nerv = (np.abs(x) < 0.02) | (np.abs(np.sin((z - np.abs(x) * 0.9) * 11)) < 0.1)
    c = np.where((nerv & (n[:, 1] > 0.5))[:, None], mistura(c, NERVURA, 0.42), c)
    c = np.where((rA(v * 1.5) > 0.5)[:, None], mistura(c, MANCHA, 0.55), c)
    r = np.sqrt((x / 0.62) ** 2 + (z / 0.69) ** 2)
    c = np.where(((r > 0.84) & (rA(v * 3) > 0.42))[:, None], mistura(c, BORDA, 0.55), c)   # manchas na borda
    c = np.where((n[:, 1] < -0.4)[:, None], PLASTRAO, c)
    pele = (z > 0.52) | (z < -0.62)
    return np.where(pele[:, None], mistura(PELE, PELE_CLARA, 0.3), c)


# ============================================================================= pescoço
def sdf_pescoco(P):
    d = capsule(P, N, HD + (0, -0.005, -0.02), 0.092, 0.08)
    d += 0.0015 * np.sin(P[..., 2] * 90)           # dobras leves da pele
    return d + 0.003 * rA(P * 2)


def cor_pescoco(v, n):
    return mistura(PELE, PELE_CLARA, (n[:, 1] < -0.2) * 0.7 + 0.2 * rB(v * 3))


# ============================================================================= cabeça e bico de urubu
OLHOS = [HD + np.array([sx * 0.062, 0.045, 0.12]) for sx in (-1, 1)]


def sdf_cabeca(P):
    d = union([
        capsule(P, HD + (0, 0.0, -0.02), HD + (0, 0.01, 0.18), 0.085, 0.07),   # crânio alongado
        capsule(P, HD + (0, 0.01, 0.15), HD + (0, -0.01, 0.3), 0.065, 0.045),  # focinho
    ], 0.05)
    bico = capsule(P, HD + (0, -0.0, 0.27), HD + (0, -0.04, 0.43), 0.04, 0.026)
    gancho = capsule(P, HD + (0, -0.04, 0.42), HD + (0, -0.12, 0.45), 0.026, 0.007)
    d = smin(d, smin(bico, gancho, 0.015), 0.025)
    for o in OLHOS:
        d = smax(d, -sphere(P, o, 0.024), 0.006)
        d = smin(d, sphere(P, o, 0.018), 0.003)
    d = smax(d, -flat(lambda q: capsule(q, HD + (0, -0.06, 0.06), HD + (0, -0.06, 0.4), 0.04, 0.015), P, HD, (0.9, 0.6, 1)), 0.01)  # boca
    return d + 0.002 * rA(P * 3)


def cor_cabeca(v, n):
    loc = v - HD
    c = mistura(PELE, PELE_CLARA, (n[:, 1] < -0.2) * 0.6 + 0.25 * rB(v * 4))
    c = np.where((loc[:, 1] > 0.05)[:, None], mistura(c, MANCHA, 0.5), c)
    for o in OLHOS:
        dist = np.linalg.norm(v - o, axis=1)
        c = np.where((dist < 0.02)[:, None], OLHO, c)
        c = np.where((dist < 0.02)[:, None] & (np.abs(np.abs(loc[:, 0]) - 0.078) < 0.006)[:, None], hexrgb("#111111"), c)
    bico = loc[:, 2] > 0.26
    return np.where(bico[:, None], mistura(BICO, BICO_PONTA, np.clip((loc[:, 2] - 0.3) * 6, 0, 1)), c)


def sdf_mandibula(P):
    return flat(lambda q: capsule(q, HD + (0, -0.05, 0.07), HD + (0, -0.075, 0.38), 0.05, 0.016), P, HD + (0, -0.06, 0.2), (0.85, 0.6, 1))


def cor_mandibula(v, n):
    loc = v - HD
    c = mistura(PELE_CLARA, PELE, 0.3)
    return np.where((loc[:, 2] > 0.25)[:, None], BICO, c)


# ============================================================================= nadadeiras com garras
def garras(sx, F, L):
    tip = F + np.array([sx * 0.56, -0.03, -0.12]) * L
    out = []
    for t in (0.5, 0.7):
        r = (0.13 + (0.06 - 0.13) * t) * L
        b = F + (tip - F) * t + np.array([0, -0.005, r * 0.75])
        out.append((b, b + np.array([sx * 0.03, -0.02, 0.06]) * L))
    return out


def _dist_seg(v, a, b):
    ab = b - a
    h = np.clip(((v - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(v - (a + h[:, None] * ab), axis=1)


def sdf_nadadeira(sx, F, L):
    def f(P):
        tip = F + np.array([sx * 0.56, -0.03, -0.12]) * L
        d = flat(lambda q: capsule(q, F, tip, 0.13 * L, 0.06 * L), P, (F + tip) / 2, (1, 0.28, 1))
        for b, e in garras(sx, F, L):   # garras na borda de ataque, saindo da própria nadadeira
            d = smin(d, capsule(P, b, e, 0.017 * L, 0.004), 0.012)
        return d + 0.002 * rA(P * 3)
    return f


def cor_nadadeira(sx, F, L):
    def f(v, n):
        c = mistura(PELE, PELE_CLARA, 0.25 + 0.4 * rB(v * 3))
        c = np.where((rA(v * 2) > 0.55)[:, None], mistura(c, MANCHA, 0.5), c)
        for b, e in garras(sx, F, L):
            mid = b + (e - b) * 0.35
            c = np.where((_dist_seg(v, mid, e) < 0.02 * L)[:, None], GARRA, c)
        return c
    return f


def main():
    partes = {}
    print("corpo…")
    partes["Corpo"] = pintar(esculpir(sdf_corpo, (-0.78, -0.2, -0.85), (0.78, 0.25, 0.75), 0.008, 26000), cor_corpo)
    print("pescoço, cabeça, mandíbula…")
    partes["Pescoco"] = pintar(esculpir(sdf_pescoco, N + (-0.15, -0.15, -0.12), HD + (0.15, 0.15, 0.05), 0.006, 4000), cor_pescoco)
    partes["Cabeca"] = pintar(esculpir(sdf_cabeca, HD + (-0.15, -0.18, -0.12), HD + (0.15, 0.15, 0.52), 0.004, 9000), cor_cabeca)
    partes["Mandibula"] = pintar(esculpir(sdf_mandibula, HD + (-0.1, -0.15, 0.0), HD + (0.1, 0.0, 0.45), 0.004, 2000), cor_mandibula)
    for nome, (sx, F, L) in NAD.items():
        lo = F + np.array([min(0, sx * 0.75), -0.12, -0.3]) * L
        hi = F + np.array([max(0, sx * 0.75), 0.1, 0.22]) * L
        lo, hi = np.minimum(lo, hi), np.maximum(lo, hi)
        partes[nome] = pintar(esculpir(sdf_nadadeira(sx, F, L), lo, hi, 0.006 * L, 3000), cor_nadadeira(sx, F, L))
    tris = exportar(partes, os.path.join(SAIDA, "gulmar.glb"))
    exportar(partes, os.path.join(SAIDA, "gulmar_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/gulmar.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome:12s} centro=({c[0]:.3f},{c[1]:.3f},{c[2]:.3f})")


if __name__ == "__main__":
    main()
