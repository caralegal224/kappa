"""Gera o modelo 3D do Grande Tambor-mordedor (Forosaevus scalpo) em peças animáveis.

Referências: lâminas do Dossiê de Kappa (Episódio II): carapaça alta em domo, ocre com manchas
avermelhadas e calombos; cabeça laranja-avermelhada de focinho enrugado e bico pesado; pernas
longas e colunares, herdadas dos Andarilhos, com garras enormes nas patas da frente.
Tamanho de um urso-negro.

Unidades em metros, frente para +Z, Y para cima. Origem no chão, sob o centro do corpo.
Peças: Corpo, Cabeca, Mandibula e, para cada pata, Coxa (pivô no ombro/quadril) e Canela
(pivô no joelho), para uma caminhada com joelhos dobrando.
Rode:  python modelos/gerar_tambor.py  ->  modelos/saida/tambor.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar,
                      smax, smin, sphere, union)

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

H = np.array([0.0, 1.02, 1.28])     # pivô da cabeça (fim do pescoço)
J = H + np.array([0.0, -0.1, 0.12])  # pivô da mandíbula
# patas: ombro/quadril (pivô da coxa), joelho (pivô da canela) e pé
PATAS = {
    "FE": (np.array([-0.6, 1.05, 0.62]), np.array([-0.7, 0.55, 0.8]), np.array([-0.72, 0.06, 0.72]), True),
    "FD": (np.array([0.6, 1.05, 0.62]), np.array([0.7, 0.55, 0.8]), np.array([0.72, 0.06, 0.72]), True),
    "TE": (np.array([-0.58, 1.0, -0.62]), np.array([-0.68, 0.55, -0.48]), np.array([-0.7, 0.06, -0.62]), False),
    "TD": (np.array([0.58, 1.0, -0.62]), np.array([0.68, 0.55, -0.48]), np.array([0.7, 0.06, -0.62]), False),
}

rA, rB = Ruido(seed=11, scale=7.0), Ruido(seed=12, scale=3.0)
rng = np.random.default_rng(5)

CARAPACA = hexrgb("#b39661")
CARAPACA_ESCURA = hexrgb("#7b5b3a")
MANCHA = hexrgb("#a2533a")
CALOMBO = hexrgb("#d5c28c")
PELE = hexrgb("#8c6943")
PELE_ESCURA = hexrgb("#5d442f")
CABECA = hexrgb("#c9613a")
CABECA_CLARA = hexrgb("#de8b5a")
BICO = hexrgb("#3b4046")
BOCA = hexrgb("#a6b5bd")
OLHO = hexrgb("#e0c040")
GARRA = hexrgb("#e3d6b4")


def topo(x, z):
    yy = 1 - (x / 0.88) ** 2 - ((z + 0.05) / 1.12) ** 2
    return 1.3 + 0.62 * np.sqrt(np.clip(yy, 0, 1))


# calombos espalhados pelo domo
CALOMBOS = []
while len(CALOMBOS) < 70:
    x, z = rng.uniform(-0.85, 0.85), rng.uniform(-1.1, 1.0)
    if (x / 0.88) ** 2 + ((z + 0.05) / 1.12) ** 2 < 0.85:
        CALOMBOS.append((x, topo(x, z) - 0.025, z, rng.uniform(0.045, 0.085)))


# ============================================================================= corpo
def sdf_corpo(P):
    d = ellipsoid(P, (0, 1.3, -0.05), (0.88, 0.62, 1.12))              # domo da carapaça
    d = smin(d, ellipsoid(P, (0, 1.08, -0.05), (0.96, 0.17, 1.18)), 0.12)   # aba da borda
    d = smin(d, ellipsoid(P, (0, 0.95, 0.0), (0.68, 0.36, 0.92)), 0.15)     # ventre
    for (x, y, z, r) in CALOMBOS:
        d = smin(d, sphere(P, (x, y, z), r), 0.05)
    neck = capsule(P, (0, 1.0, 0.75), H, 0.27, 0.22)
    neck += 0.012 * np.sin(P[..., 2] * 40)                               # pele enrugada
    d = smin(d, neck, 0.12)
    d = smin(d, capsule(P, (0, 0.95, -1.0), (0, 0.72, -1.45), 0.14, 0.035), 0.08)   # cauda curta
    for nome, (S0, K, F, frente) in PATAS.items():                     # ombros/quadris
        d = smin(d, sphere(P, S0, 0.22), 0.12)
    return d + 0.012 * rA(P)


def cor_corpo(v, n):
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    c = mistura(CARAPACA, CARAPACA_ESCURA, 0.35 + 0.5 * rB(v))
    c = np.where((rA(v * 1.3) > 0.35)[:, None], mistura(c, MANCHA, 0.75), c)
    for (cx, cy, cz, r) in CALOMBOS:
        dist = np.linalg.norm(v - np.array([cx, cy, cz]), axis=1)
        c = np.where((dist < r * 1.05)[:, None], mistura(c, CALOMBO, 0.45), c)
    borda = (y < 1.15) & (y > 0.98) & (n[:, 1] < 0.5)
    c = np.where(borda[:, None], mistura(c, CARAPACA_ESCURA, 0.6), c)
    pele = mistura(PELE, PELE_ESCURA, 0.3 + 0.5 * rB(v * 2))
    ventre = (y < 1.0) | (z > 0.95) | (z < -1.1)
    return np.where(ventre[:, None], pele, c)


# ============================================================================= cabeça
OLHOS = [H + np.array([sx * 0.2, 0.13, 0.36]) for sx in (-1, 1)]


def sdf_cabeca(P):
    parts = [
        ellipsoid(P, H + (0, 0.05, 0.16), (0.28, 0.25, 0.32)),            # crânio
        capsule(P, H + (0, 0.03, 0.3), H + (0, -0.02, 0.6), 0.22, 0.14),   # focinho que afunila
        sphere(P, H + (0.15, 0.17, 0.3), 0.07), sphere(P, H + (-0.15, 0.17, 0.3), 0.07),  # sobrancelhas
    ]
    d = union(parts, 0.08)
    bico = flat(lambda q: capsule(q, H + (0, -0.03, 0.56), H + (0, -0.13, 0.8), 0.16, 0.05), P, H + (0, -0.07, 0.68), (0.85, 1, 1))
    d = smin(d, smin(bico, capsule(P, H + (0, -0.11, 0.79), H + (0, -0.22, 0.82), 0.05, 0.015), 0.03), 0.05)
    d += 0.004 * np.sin(P[..., 2] * 55) * (P[..., 2] > H[2] + 0.3) * (P[..., 1] > H[1])   # focinho enrugado
    for o in OLHOS:
        d = smax(d, -sphere(P, o, 0.05), 0.015)
        d = smin(d, sphere(P, o, 0.038), 0.005)
    d = smax(d, -flat(lambda q: capsule(q, H + (0, -0.2, 0.15), H + (0, -0.2, 0.7), 0.15, 0.05), P, H, (0.9, 0.6, 1)), 0.03)  # boca
    return d + 0.006 * rA(P * 2)


def cor_cabeca(v, n):
    loc = v - H
    c = mistura(CABECA, CABECA_CLARA, 0.3 + 0.5 * rB(v * 3))
    c = np.where((loc[:, 1] > 0.18)[:, None], mistura(c, MANCHA, 0.4), c)
    for o in OLHOS:
        dist = np.linalg.norm(v - o, axis=1)
        c = np.where((dist < 0.09)[:, None], mistura(c, hexrgb("#6a3424"), 0.6), c)
        c = np.where((dist < 0.041)[:, None], OLHO, c)
        c = np.where((dist < 0.041)[:, None] & (np.abs(np.abs(loc[:, 0]) - 0.235) < 0.012)[:, None], hexrgb("#111111"), c)
    bico = (loc[:, 2] > 0.6) & (loc[:, 1] < 0.03)
    return np.where(bico[:, None], BICO, c)


# ============================================================================= mandíbula
def sdf_mandibula(P):
    d = flat(lambda q: capsule(q, H + (0, -0.16, 0.18), H + (0, -0.21, 0.68), 0.17, 0.05), P, H + (0, -0.18, 0.42), (0.85, 0.6, 1))
    return smin(d, capsule(P, H + (0, -0.2, 0.66), H + (0, -0.12, 0.72), 0.04, 0.012), 0.03)


def cor_mandibula(v, n):
    loc = v - H
    c = np.where((n[:, 1] > 0.45)[:, None], BOCA, mistura(CABECA, CABECA_CLARA, 0.3))
    return np.where((loc[:, 2] > 0.58)[:, None], BICO, c)


# ============================================================================= patas
def sdf_coxa(S0, K, frente):
    def f(P):
        d = capsule(P, S0, K, 0.2 if frente else 0.22, 0.16)
        d = smin(d, ellipsoid(P, S0 + (K - S0) * 0.3, (0.21, 0.26, 0.21)), 0.08)   # músculo
        return d + 0.01 * rA(P * 1.5)
    return f


def sdf_canela(K, F, frente):
    sx = np.sign(K[0])
    def f(P):
        d = capsule(P, K, F + (0, 0.08, 0), 0.16, 0.14)
        d = smin(d, ellipsoid(P, F + (0, 0.04, 0.06), (0.19, 0.09, 0.24)), 0.07)   # pé
        n = 4 if frente else 3
        L = 0.3 if frente else 0.17
        for k in range(n):
            dx = (k - (n - 1) / 2) * 0.09
            b = F + np.array([dx, 0.06, 0.22])
            mid = b + np.array([dx * 0.3, 0.02, L * 0.6])
            tip = b + np.array([dx * 0.5, -0.06, L])
            d = smin(d, smin(capsule(P, b, mid, 0.045, 0.03), capsule(P, mid, tip, 0.03, 0.006), 0.02), 0.03)
        return d + 0.008 * rA(P * 2)
    return f


def cor_perna(v, n):
    c = mistura(PELE, PELE_ESCURA, 0.25 + 0.55 * rB(v * 2.5))
    c = np.where((rA(v * 2) > 0.45)[:, None], mistura(c, MANCHA, 0.35), c)
    return c


def cor_canela(F, frente):
    def f(v, n):
        c = cor_perna(v, n)
        garra = (v[:, 2] - F[2] > 0.25) & (v[:, 1] < F[1] + 0.12)
        return np.where(garra[:, None], GARRA, c)
    return f


def main():
    partes = {}
    print("corpo…")
    partes["Corpo"] = pintar(esculpir(sdf_corpo, (-1.15, 0.45, -1.6), (1.15, 2.05, 1.55), 0.02, 34000), cor_corpo)
    print("cabeça…")
    partes["Cabeca"] = pintar(esculpir(sdf_cabeca, H + (-0.45, -0.42, -0.25), H + (0.45, 0.4, 1.0), 0.009, 12000), cor_cabeca)
    partes["Mandibula"] = pintar(esculpir(sdf_mandibula, H + (-0.3, -0.42, 0.0), H + (0.3, 0.0, 0.85), 0.008, 3000), cor_mandibula)
    for nome, (S0, K, F, frente) in PATAS.items():
        print("pata", nome, "…")
        lo, hi = np.minimum(S0, K) - 0.35, np.maximum(S0, K) + 0.35
        partes["Coxa" + nome] = pintar(esculpir(sdf_coxa(S0, K, frente), lo, hi, 0.014, 3000), cor_perna)
        lo, hi = np.minimum(K, F) - np.array([0.35, 0.2, 0.35]), np.maximum(K, F) + np.array([0.35, 0.3, 0.65])
        partes["Canela" + nome] = pintar(esculpir(sdf_canela(K, F, frente), lo, hi, 0.012, 4000), cor_canela(F, frente))
    tris = exportar(partes, os.path.join(SAIDA, "tambor.glb"))
    exportar(partes, os.path.join(SAIDA, "tambor_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/tambor.glb", tris, "triângulos")
    import trimesh
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome:10s} centro=({c[0]:.3f},{c[1]:.3f},{c[2]:.3f})")


if __name__ == "__main__":
    main()
