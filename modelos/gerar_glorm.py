"""Gera o modelo 3D do Glorm (Necrochelus parksihuii) em peças animáveis.

Referências: Dossiê de Kappa. O maior dos carniceiros: quase do comprimento do Rafael e meia
tonelada mais pesado; peito largo e patas curtas e robustas, como as de um hipopótamo, e quase tão
feroz quanto um. Esconde-se sob as cortinas de raízes e, com o enorme bico curvo, força a abertura
das carcaças blindadas e segmentadas, abrindo caminho para a guilda da limpeza (Gulmar, Blundrith).
Lâminas: pele azul-petróleo escura com marmoreado ciano-claro, cabeça maciça, bico em gancho pálido
(bege, como o de um papagaio ou de um abutre), olho avermelhado, patas escamosas com garras.

O bico é pensado para encaixar: o bico superior (ranfoteca) desce em gancho À FRENTE da ponta do
bico inferior, e a linha da boca é a borda de baixo do bico superior. A mandíbula (bico inferior)
gira no pivô J, logo abaixo dessa linha, e abre para baixo sem atravessar a cabeça.

Unidades em metros, frente para +Z, Y para cima. Origem no chão, sob o centro do corpo.
Peças: Corpo, Cabeca, Mandibula, Cauda e, para cada pata, Coxa (pivô no ombro/quadril) e Canela
(pivô no joelho).
Rode:  python modelos/gerar_glorm.py  ->  modelos/saida/glorm.glb (web) e glorm_roblox.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, box, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar,
                      smax, smin, sphere, union)

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

H = np.array([0.0, 1.5, 2.55])          # pivô da cabeça (fim do pescoço curto)
BOCA_Y = -0.12                           # linha da boca, relativa a H
J = H + np.array([0.0, BOCA_Y - 0.06, 0.3])   # pivô da mandíbula (canto da boca)
PATAS = {
    "FE": (np.array([-1.12, 1.25, 1.3]), np.array([-1.3, 0.62, 1.42]), np.array([-1.32, 0.0, 1.38]), True),
    "FD": (np.array([1.12, 1.25, 1.3]), np.array([1.3, 0.62, 1.42]), np.array([1.32, 0.0, 1.38]), True),
    "TE": (np.array([-1.08, 1.2, -1.55]), np.array([-1.26, 0.6, -1.72]), np.array([-1.28, 0.0, -1.62]), False),
    "TD": (np.array([1.08, 1.2, -1.55]), np.array([1.26, 0.6, -1.72]), np.array([1.28, 0.0, -1.62]), False),
}
T0 = np.array([0.0, 1.15, -2.35])        # base da cauda

rA, rB, rC = Ruido(seed=201, scale=2.6), Ruido(seed=202, scale=1.1), Ruido(seed=203, scale=7.0)

PELE = hexrgb("#24414c")
PELE_ESC = hexrgb("#142a33")
PELE_CLARA = hexrgb("#3d6470")
MARMORE = hexrgb("#86cdd6")
CASCO = hexrgb("#1f3a45")
CASCO_CLARO = hexrgb("#33596a")
VENTRE = hexrgb("#5d7a7c")
BICO = hexrgb("#dccaa0")
BICO_ESC = hexrgb("#a58c66")
BICO_PONTA = hexrgb("#6e5a45")
OLHO = hexrgb("#c8362a")
PUPILA = hexrgb("#1a0c0a")
GARRA = hexrgb("#d6c9ae")


def marmore(v, escala=1.0, larg=0.07):
    """Veios ciano: linhas onde o ruído cruza o zero (parecem mármore)."""
    a = np.abs(rA(v * escala) + 0.35 * rC(v * escala * 0.6))
    return np.clip(1 - a / larg, 0, 1)


def topo(x, z):
    yy = 1 - (x / 1.62) ** 2 - ((z + 0.2) / 2.3) ** 2
    return 1.45 + 1.1 * np.sqrt(np.clip(yy, 0, 1))


# ============================================================================= corpo
def sdf_corpo(P):
    d = ellipsoid(P, (0, 1.45, -0.2), (1.62, 1.1, 2.3))                     # carapaça baixa e larga
    d = smax(d, -(P[..., 1] - 1.05), 0.12)                                    # corta embaixo (borda)
    d = smin(d, ellipsoid(P, (0, 1.12, -0.15), (1.5, 0.48, 2.05)), 0.18)      # corpo/plastrão
    d = smin(d, ellipsoid(P, (0, 1.25, 1.55), (1.22, 0.72, 0.85)), 0.3)       # peito largo, de hipopótamo
    d = smin(d, capsule(P, (0, 1.3, 1.7), (0, 1.42, 2.55), 0.66, 0.6), 0.25)  # pescoço curto e grosso
    for sx in (-1, 1):                                                         # ombros e quadris
        d = smin(d, ellipsoid(P, (sx * 1.05, 1.15, 1.25), (0.5, 0.48, 0.5)), 0.2)
        d = smin(d, ellipsoid(P, (sx * 1.02, 1.1, -1.5), (0.46, 0.44, 0.46)), 0.2)
    # escudos: sulcos rasos numa grade hexagonal aproximada
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    sulco = np.minimum(np.abs(np.sin(x * 2.2 + 0.4 * np.sin(z * 1.7))), np.abs(np.sin(z * 1.9)))
    d += 0.02 * np.clip(1 - sulco / 0.1, 0, 1) * np.clip((y - 1.6) * 5, 0, 1)
    # borda serrilhada atrás
    for a in np.linspace(np.pi * 0.65, np.pi * 1.35, 9):
        rim = np.array([1.55 * np.sin(a), 1.12, -0.2 + 2.2 * np.cos(a)])
        d = smin(d, capsule(P, rim, rim + np.array([0.1 * np.sin(a), -0.06, 0.22 * np.cos(a)]), 0.12, 0.03), 0.06)
    # dobras do pescoço
    d += 0.025 * np.sin(z * 18) * np.clip(np.minimum(z - 1.9, 2.6 - z) * 8, 0, 1) * np.clip((1.9 - y) * 5, 0, 1)
    return d + 0.012 * rB(P * 2) + 0.004 * rC(P)


def cor_corpo(v, n):
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    casco = mistura(CASCO, CASCO_CLARO, 0.35 + 0.5 * rB(v * 1.5))
    casco = mistura(casco, MARMORE, marmore(v, 1.0, 0.06) * 0.85)
    pele = mistura(PELE, PELE_CLARA, 0.3 + 0.5 * rB(v * 2))
    pele = mistura(pele, MARMORE, marmore(v, 1.6, 0.05) * 0.7)
    pele = mistura(pele, PELE_ESC, np.clip(-n[:, 1], 0, 1) * 0.5)
    e_casco = (y > topo(x, z) - 0.18) & (y > 1.2) & (z < 1.75)
    c = np.where(e_casco[:, None], casco, pele)
    ventre = (y < 1.0) & (z < 1.2)
    c = np.where(ventre[:, None], mistura(VENTRE, PELE, 0.3 + 0.3 * rB(v)), c)
    return c


# ============================================================================= cabeça
OLHOS = [H + np.array([sx * 0.5, 0.36, 0.55]) for sx in (-1, 1)]


def bico_sup(P):
    """Ranfoteca: larga atrás, achatada dos lados, descendo em gancho na ponta."""
    q = P
    a = flat(lambda r: capsule(r, H + (0, 0.22, 0.85), H + (0, 0.12, 1.4), 0.4, 0.27), q, H + (0, 0.15, 1.1), (0.78, 1, 1))
    b = flat(lambda r: capsule(r, H + (0, 0.12, 1.4), H + (0, -0.12, 1.68), 0.27, 0.15), q, H + (0, 0, 1.55), (0.7, 1, 1))
    g = flat(lambda r: capsule(r, H + (0, -0.12, 1.68), H + (0, -0.52, 1.66), 0.15, 0.035), q, H + (0, -0.3, 1.67), (0.75, 1, 1))
    d = smin(smin(a, b, 0.1), g, 0.08)
    # cúlmen (crista do bico) marcado
    d = smin(d, capsule(q, H + (0, 0.58, 0.95), H + (0, 0.22, 1.66), 0.07, 0.04), 0.06)
    return d


def boca_vazia(P):
    """Espaço sob a linha da boca, até a parte de dentro do gancho, onde a mandíbula se encaixa."""
    return box(P, H + (0, BOCA_Y - 0.7, 0.98), (0.8, 0.7, 0.62), 0.15)


def sdf_cabeca(P):
    d = union([
        ellipsoid(P, H + (0, 0.2, 0.3), (0.66, 0.58, 0.72)),                  # crânio maciço
        ellipsoid(P, H + (0.46, 0.02, 0.12), (0.28, 0.42, 0.5)),              # músculos da mordida
        ellipsoid(P, H + (-0.46, 0.02, 0.12), (0.28, 0.42, 0.5)),
        capsule(P, H + (0.42, 0.5, 0.35), H + (0.3, 0.5, 0.78), 0.12, 0.08),  # sobrancelhas pesadas
        capsule(P, H + (-0.42, 0.5, 0.35), H + (-0.3, 0.5, 0.78), 0.12, 0.08),
    ], 0.16)
    d = smin(d, bico_sup(P), 0.1)
    d = smax(d, -boca_vazia(P), 0.07)                                         # tira o que fica sob a linha da boca
    # narinas no topo do bico
    for sx in (-1, 1):
        d = smax(d, -sphere(P, H + (sx * 0.1, 0.42, 1.12), 0.04), 0.015)
    for o in OLHOS:
        d = smax(d, -sphere(P, o, 0.11), 0.03)
        d = smin(d, sphere(P, o, 0.085), 0.01)
    d += 0.008 * rC(P * 2) * np.clip((H[2] + 0.9 - P[..., 2]) * 5, 0, 1)
    return d


def e_bico_sup(v):
    """0..1: quanto o ponto pertence à queratina do bico (perto da superfície do bico superior)."""
    return np.clip(1 - (bico_sup(v) - 0.01) / 0.04, 0, 1)


def cor_cabeca(v, n):
    loc = v - H
    c = mistura(PELE, PELE_CLARA, 0.3 + 0.5 * rB(v * 2.5))
    c = mistura(c, MARMORE, marmore(v, 2.4, 0.06) * 0.75)
    c = mistura(c, PELE_ESC, np.clip(-n[:, 1], 0, 1) * 0.4)
    bico = mistura(BICO, BICO_ESC, 0.25 + 0.4 * np.clip(-n[:, 1], 0, 1) + 0.2 * rC(v * 3))
    bico = mistura(bico, BICO_PONTA, np.clip((loc[:, 2] - 1.5) * 4, 0, 1) * np.clip(-loc[:, 1] * 3, 0, 1))
    c = mistura(c, bico, e_bico_sup(v))
    for o in OLHOS:
        dist = np.linalg.norm(v - o, axis=1)
        c = np.where((dist < 0.2)[:, None], mistura(c, PELE_ESC, 1 - dist / 0.2 + 0.2), c)
        c = np.where((dist < 0.095)[:, None], OLHO, c)
        foco = np.abs(v[:, 0]) > np.abs(o[0]) + 0.06
        c = np.where(((dist < 0.095) & foco & (np.abs(v[:, 1] - o[1]) < 0.03))[:, None], PUPILA, c)
    return c


# ============================================================================= mandíbula (bico inferior)
def sdf_mandibula(P):
    topo_boca = H[1] + BOCA_Y - 0.035
    d = flat(lambda r: capsule(r, J + (0, -0.1, -0.05), H + (0, BOCA_Y - 0.22, 1.46), 0.5, 0.17), P, J + (0, -0.15, 0.5), (0.86, 0.8, 1))
    d = smin(d, capsule(P, H + (0, BOCA_Y - 0.2, 1.42), H + (0, BOCA_Y - 0.08, 1.52), 0.08, 0.04), 0.05)   # ponta que sobe
    d = smin(d, ellipsoid(P, J + (0, -0.12, 0.05), (0.5, 0.28, 0.32)), 0.12)                          # garganta
    d = smax(d, P[..., 1] - topo_boca, 0.03)                                  # não passa da linha da boca
    # mais estreito que o bico superior, para ficar por dentro dele
    d = smax(d, np.abs(P[..., 0]) - (0.56 - 0.32 * np.clip((P[..., 2] - J[2] - 0.2) / 0.9, 0, 1)), 0.04)
    return d + 0.006 * rC(P * 2)


def cor_mandibula(v, n):
    loc = v - H
    c = mistura(VENTRE, PELE_CLARA, 0.4 + 0.3 * rB(v * 3))
    bico = mistura(BICO, BICO_ESC, 0.35 + 0.4 * np.clip(-n[:, 1], 0, 1))
    return mistura(c, bico, np.clip((loc[:, 2] - 0.7) * 6, 0, 1))


# ============================================================================= patas curtas de hipopótamo
def sdf_coxa(S0, K):
    def f(P):
        d = capsule(P, S0, K, 0.42, 0.36)
        d = smin(d, ellipsoid(P, S0 + (K - S0) * 0.35, (0.43, 0.42, 0.43)), 0.1)
        return d + 0.01 * rB(P * 3)
    return f


def sdf_canela(K, F, frente):
    def f(P):
        d = capsule(P, K, F + (0, 0.3, 0), 0.36, 0.38)
        d = smin(d, ellipsoid(P, F + (0, 0.1, 0.06), (0.42, 0.14, 0.44)), 0.1)   # pé largo
        n = 4 if frente else 3
        for k in range(n):
            a = (k - (n - 1) / 2) * 0.42
            b = F + np.array([np.sin(a) * 0.32, 0.1, np.cos(a) * 0.36 + 0.05])
            tip = b + np.array([np.sin(a) * 0.12, -0.09, np.cos(a) * 0.16])
            d = smin(d, capsule(P, b, tip, 0.07, 0.015), 0.03)
        # escamas grandes na frente da perna
        esc = np.abs(np.sin(P[..., 1] * 16)) * np.abs(np.sin(P[..., 0] * 14))
        d -= 0.012 * np.clip((esc - 0.5) * 5, 0, 1)
        d = smax(d, -(P[..., 1] + 0.02), 0.03)                                   # sola plana e fechada, no chão
        return d + 0.006 * rC(P)
    return f


def cor_perna(F=None):
    def f(v, n):
        c = mistura(PELE, PELE_CLARA, 0.3 + 0.5 * rB(v * 3))
        c = mistura(c, MARMORE, marmore(v, 2.0, 0.05) * 0.55)
        esc = (np.abs(np.sin(v[:, 1] * 16)) * np.abs(np.sin(v[:, 0] * 14))) < 0.12
        c = np.where(esc[:, None], mistura(c, PELE_ESC, 0.6), c)
        if F is not None:
            pe = (v[:, 1] < F[1] + 0.12) & (np.linalg.norm((v - F)[:, [0, 2]], axis=1) > 0.38)
            c = np.where(pe[:, None], GARRA, c)
        return c
    return f


# ============================================================================= cauda
def sdf_cauda(P):
    d = capsule(P, T0, T0 + (0, -0.45, -0.95), 0.4, 0.05)
    for k in range(4):
        z = T0[2] - 0.15 - k * 0.22
        d = smin(d, capsule(P, (0, T0[1] + 0.28 - k * 0.11, z), (0, T0[1] + 0.36 - k * 0.11, z - 0.1), 0.06, 0.01), 0.04)
    return d + 0.006 * rC(P)


def cor_cauda(v, n):
    c = mistura(PELE, PELE_CLARA, 0.3 + 0.4 * rB(v * 3))
    return mistura(c, MARMORE, marmore(v, 2.0, 0.05) * 0.6)


def main():
    partes = {}
    print("corpo…")
    partes["Corpo"] = pintar(esculpir(sdf_corpo, (-1.9, 0.2, -2.9), (1.9, 2.75, 3.3), 0.03, 30000), cor_corpo)
    print("cabeça…")
    partes["Cabeca"] = pintar(esculpir(sdf_cabeca, H + (-0.9, -0.75, -0.6), H + (0.9, 0.95, 1.95), 0.014, 20000), cor_cabeca)
    partes["Mandibula"] = pintar(esculpir(sdf_mandibula, H + (-0.8, -1.0, -0.7), H + (0.8, 0.05, 1.8), 0.013, 5000), cor_mandibula)
    for nome, (S0, K, F, frente) in PATAS.items():
        print("pata", nome, "…")
        lo, hi = np.minimum(S0, K) - 0.55, np.maximum(S0, K) + 0.55
        partes["Coxa" + nome] = pintar(esculpir(sdf_coxa(S0, K), lo, hi, 0.025, 3500), cor_perna())
        lo, hi = np.minimum(K, F) - np.array([0.65, 0.25, 0.65]), np.maximum(K, F) + np.array([0.65, 0.5, 0.75])
        partes["Canela" + nome] = pintar(esculpir(sdf_canela(K, F, frente), lo, hi, 0.02, 4500), cor_perna(F))
    print("cauda…")
    partes["Cauda"] = pintar(esculpir(sdf_cauda, T0 + (-0.55, -0.7, -1.2), T0 + (0.55, 0.55, 0.45), 0.02, 3000), cor_cauda)
    tris = exportar(partes, os.path.join(SAIDA, "glorm.glb"))
    exportar(partes, os.path.join(SAIDA, "glorm_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/glorm.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome:10s} centro=({c[0]:.4f},{c[1]:.4f},{c[2]:.4f}) tris={len(m.faces)}")


if __name__ == "__main__":
    main()
