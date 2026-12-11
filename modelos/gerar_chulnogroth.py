"""Gera o modelo 3D da Chulnogroth (Palupondicollum nicoleii) em peças animáveis.

Referências: lâminas do Dossiê de Kappa (Episódio VII): a primeira verdadeira titã de Kappa, 15 m e
22 t. Carapaça baixa e longa; patas como colunas, de elefante; pescoço enorme, anelado, que se curva
como uma tromba e afina até a cabeça; a cabeça termina num snorkel longo e pontudo (o "chifre"),
com a boca em bico embaixo; olho azul pequeno; pele marrom-rosada enrugada, manchas esverdeadas e
uma faixa vermelho-alaranjada na lateral do pescoço e na borda da carapaça.

Unidades em metros, frente para +Z, Y para cima. Origem no chão, sob o centro do corpo.
Peças: Corpo, Pescoco1..3 (em cadeia), Cabeca, Mandibula, e Coxa/Canela de cada pata.
Rode:  python modelos/gerar_chulnogroth.py  ->  modelos/saida/chulnogroth.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, box, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar,
                      smax, smin, sphere, union)

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

# cadeia do pescoço: P0 (sai da carapaça) -> P1 -> P2 -> H (cabeça)
P0 = np.array([0.0, 4.6, 4.5])
P1 = np.array([0.0, 5.9, 6.5])
P2 = np.array([0.0, 7.1, 8.1])
H = np.array([0.0, 7.9, 9.4])
J = H + np.array([0.0, -0.46, 0.25])  # pivô da mandíbula (canto da boca, logo abaixo da linha da boca)
RAIOS = [(1.3, 1.08), (1.08, 0.9), (0.9, 0.74)]
PATAS = {
    "FE": (np.array([-2.55, 3.6, 3.1]), np.array([-2.8, 1.9, 3.3]), np.array([-2.8, 0.0, 3.2])),
    "FD": (np.array([2.55, 3.6, 3.1]), np.array([2.8, 1.9, 3.3]), np.array([2.8, 0.0, 3.2])),
    "TE": (np.array([-2.5, 3.5, -3.3]), np.array([-2.75, 1.85, -3.5]), np.array([-2.75, 0.0, -3.4])),
    "TD": (np.array([2.5, 3.5, -3.3]), np.array([2.75, 1.85, -3.5]), np.array([2.75, 0.0, -3.4])),
}

rA, rB, rC = Ruido(seed=31, scale=2.2), Ruido(seed=32, scale=0.9), Ruido(seed=33, scale=5.0)
rng = np.random.default_rng(9)

# paleta do dossiê: dorso salmão-alaranjado, faixa vermelha viva separando dorso e flancos,
# flancos e ventre cinza-malva
DORSO = hexrgb("#cc8466")
DORSO_CLARO = hexrgb("#dea283")
FLANCO = hexrgb("#76626a")
FLANCO_ESC = hexrgb("#5e4c53")
PELE = FLANCO
PELE_ESCURA = FLANCO_ESC
PELE_CLARA = hexrgb("#98848a")
VERDOSO = hexrgb("#7d9083")
FAIXA = hexrgb("#de5a40")
VENTRE = hexrgb("#9a8786")
CASCO = DORSO
CASCO_CLARO = DORSO_CLARO
SULCO = hexrgb("#a8735c")
MUSGO = hexrgb("#6f8240")
BICO = hexrgb("#6a5a58")
BICO_ESCURO = hexrgb("#3e3336")
OLHO = hexrgb("#2b6fd2")
UNHA = hexrgb("#d9cdb6")


def seg_param(P, a, b):
    """Posição ao longo do segmento a->b (0..1) e distância ao eixo."""
    ab = b - a
    h = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1)
    return h, np.linalg.norm(P - (a + h[..., None] * ab), axis=-1)


def pele_tricolor(v, n, faixa=0.75, larg=0.75):
    """Dorso salmão em cima, faixa vermelha no meio, flanco cinza-malva embaixo (pela normal)."""
    dors = mistura(DORSO, DORSO_CLARO, 0.25 + 0.5 * rB(v * 1.5))
    flan = mistura(FLANCO, FLANCO_ESC, 0.25 + 0.55 * rB(v * 1.7))
    ny = n[:, 1] + 0.07 * rC(v * 1.3)
    t = np.clip((ny - 0.12) / 0.22, 0, 1)                       # 0 = flanco, 1 = dorso
    c = mistura(flan, dors, t)
    w = np.clip(1 - np.abs(ny - 0.2) / (0.13 * larg), 0, 1)     # faixa vermelha, borda suave
    c = mistura(c, FAIXA, faixa * w)
    return np.where((ny < -0.45)[:, None], mistura(c, VENTRE, 0.5), c)


# ============================================================================= corpo
def topo(x, z):
    yy = 1 - (x / 3.6) ** 2 - (z / 5.2) ** 2
    return 4.3 + 2.0 * np.sqrt(np.clip(yy, 0, 1))


MUSGOS = []
while len(MUSGOS) < 15:
    x, z = rng.uniform(-3, 3), rng.uniform(-4.5, 4)
    if (x / 3.6) ** 2 + (z / 5.2) ** 2 < 0.8:
        MUSGOS.append((x, topo(x, z) - 0.08, z, rng.uniform(0.25, 0.55)))


def sdf_corpo(P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    d = ellipsoid(P, (0, 4.3, 0), (3.6, 2.0, 5.2))                  # carapaça baixa e longa
    d = smax(d, y - (4.3 + 2.0 * 0.92), 0.6)                         # topo achatado
    d = smin(d, ellipsoid(P, (0, 3.95, -0.1), (3.85, 0.45, 5.45)), 0.35)  # borda
    d = smin(d, ellipsoid(P, (0, 3.3, 0.1), (3.1, 1.35, 4.5)), 0.5)       # barriga
    # placas da carapaça (sulcos rasos) e textura áspera
    sulco = np.minimum(np.abs(np.sin(x * 1.15)), np.abs(np.sin(z * 0.95 + 0.4)))
    d += 0.035 * (sulco < 0.1) * (y > 4.9)
    for (mx, my, mz, r) in MUSGOS:                                  # tufos de musgo
        d = smin(d, ellipsoid(P, (mx, my - r * 0.2, mz), (r * 1.3, r * 0.32, r * 1.3)), 0.12)
    d = smin(d, capsule(P, P0 + (0, -0.2, -0.6), P0 + (0, 0.0, 0.4), 1.4, 1.32), 0.4)   # base do pescoço
    d = smin(d, capsule(P, (0, 3.6, -4.9), (0, 2.6, -7.3), 0.85, 0.15), 0.4)           # cauda grossa
    for (S0, K, F) in PATAS.values():
        d = smin(d, sphere(P, S0, 1.0), 0.45)                       # ombros e quadris
    d += 0.04 * rA(P) + 0.015 * rC(P)
    return d


def cor_corpo(v, n):
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    c = mistura(CASCO, CASCO_CLARO, 0.25 + 0.55 * rB(v))
    sulco = np.minimum(np.abs(np.sin(x * 1.15)), np.abs(np.sin(z * 0.95 + 0.4))) < 0.12
    c = np.where((sulco & (y > 4.9))[:, None], mistura(c, SULCO, 0.3 + 0.2 * rB(v * 3)), c)       # sulcos das placas
    c = np.where((rA(v * 1.4) > 0.45)[:, None], mistura(c, SULCO, 0.3), c)       # manchas de desgaste
    for (mx, my, mz, r) in MUSGOS:
        dist = np.linalg.norm(v - np.array([mx, my, mz]), axis=1)
        c = np.where(((dist < r * 1.4) & (rC(v * 2) > -0.2))[:, None], mistura(c, MUSGO, 0.6), c)
    # borda da carapaça: faixa vermelha larga e viva, como no dossiê
    borda = (y > 3.85 + 0.08 * rC(v)) & (y < 4.15 + 0.08 * rC(v)) & (n[:, 1] < 0.6)
    c = np.where(borda[:, None], mistura(c, FAIXA, 0.78), c)
    abaixo = (y <= 3.75 + 0.08 * rC(v)) & (n[:, 1] < 0.6)
    c = np.where(abaixo[:, None], mistura(FLANCO, FLANCO_ESC, 0.3 + 0.5 * rB(v * 1.5)), c)
    pele = (y < 3.6) | (z > 4.4) | (z < -5.0)
    cp = pele_tricolor(v, n)
    return np.where(pele[:, None], cp, c)


# ============================================================================= pescoço anelado (3 segmentos)
CADEIA = [(P0, P1), (P1, P2), (P2, H)]


def sdf_pescoco(i):
    a, b = CADEIA[i]
    ra, rb = RAIOS[i]
    def f(P):
        d = capsule(P, a - (b - a) * 0.08, b + (b - a) * 0.08, ra, rb)
        h, _ = seg_param(P, a, b)
        s = h * np.linalg.norm(b - a)
        d += 0.022 * np.abs(np.sin(s * 4.2 + i * 1.3)) * (0.7 + 0.3 * rB(P * 2))   # anéis do pescoço
        d += 0.025 * rA(P * 1.3) + 0.01 * rC(P)
        return d
    return f


def cor_pescoco(i):
    a, b = CADEIA[i]
    def f(v, n):
        c = pele_tricolor(v, n, 0.78, 0.9)
        h, _ = seg_param(v, a, b)
        s = h * np.linalg.norm(b - a)
        anel = np.abs(np.sin(s * 4.2 + i * 1.3)) < 0.18
        return np.where(anel[:, None], mistura(c, FLANCO_ESC, 0.25), c)    # vincos dos anéis, sutis
    return f


# ============================================================================= cabeça com snorkel
OLHOS = [H + np.array([sx * 0.56, 0.22, 0.75]) for sx in (-1, 1)]


BOCA_Y = -0.4                          # linha da boca (borda do bico superior), relativa a H


def bico_sup(P):
    """Bico superior (ranfoteca) sob o snorkel: largo atrás, achatado dos lados, em gancho na ponta.
    O gancho desce À FRENTE da ponta do bico inferior, como num bico de verdade."""
    a = flat(lambda r: capsule(r, H + (0, -0.15, 0.9), H + (0, -0.3, 1.75), 0.52, 0.28), P, H + (0, -0.2, 1.3), (0.86, 1, 1))
    g = flat(lambda r: capsule(r, H + (0, -0.36, 1.82), H + (0, -0.98, 1.84), 0.24, 0.06), P, H + (0, -0.65, 1.83), (0.75, 1, 1))
    d = smin(a, g, 0.14)
    return smin(d, capsule(P, H + (0, 0.25, 1.0), H + (0, -0.05, 1.86), 0.09, 0.05), 0.08)   # cúlmen


def boca_vazia(P):
    """Espaço sob a linha da boca, até a face de dentro do gancho: ali se encaixa o bico inferior."""
    return box(P, H + (0, BOCA_Y - 0.75, 0.8), (0.95, 0.75, 0.75), 0.15)


def sdf_cabeca(P):
    d = union([
        capsule(P, H + (0, -0.05, -0.25), H + (0, 0.05, 0.9), 0.78, 0.6),        # crânio alongado
        capsule(P, H + (0, 0.2, 0.7), H + (0, 0.75, 2.0), 0.5, 0.24),             # snorkel que afina
        capsule(P, H + (0, 0.75, 1.95), H + (0, 1.05, 2.55), 0.24, 0.06),          # ponta do "chifre"
    ], 0.3)
    d = smin(d, bico_sup(P), 0.2)
    d = smax(d, -boca_vazia(P), 0.07)                                         # nada abaixo da linha da boca
    d += 0.03 * np.abs(np.sin((P[..., 2] - H[2]) * 9)) * np.clip((H[2] + 0.6 - P[..., 2]) * 5, 0, 1)   # rugas da nuca
    for o in OLHOS:
        d = smax(d, -sphere(P, o, 0.13), 0.04)
        d = smin(d, sphere(P, o, 0.1), 0.01)
        d = smin(d, capsule(P, o + (0, 0.12, -0.08), o + (0, 0.14, 0.12), 0.07, 0.05), 0.05)   # pálpebra
    nar = H + np.array([0, 1.02, 2.5])                                   # narinas na ponta do snorkel
    d = smax(d, -sphere(P, nar + (0.06, 0, 0), 0.045), 0.01)
    d = smax(d, -sphere(P, nar + (-0.06, 0, 0), 0.045), 0.01)
    return d + 0.02 * rA(P * 1.5) + 0.008 * rC(P)


def cor_cabeca(v, n):
    loc = v - H
    c = pele_tricolor(v, n, 0.7)
    c = np.where((loc[:, 2] > 1.4)[:, None], mistura(c, FLANCO, np.clip((loc[:, 2] - 1.4) * 0.8, 0, 0.6)), c)   # ponta do snorkel acinzentada
    for o in OLHOS:
        dist = np.linalg.norm(v - o, axis=1)
        c = np.where((dist < 0.105)[:, None], OLHO, c)
        c = np.where((dist < 0.105)[:, None] & (np.abs(np.abs(loc[:, 0]) - 0.655) < 0.02)[:, None], hexrgb("#0c1424"), c)
    bico = mistura(BICO, BICO_ESCURO, 0.3 + 0.4 * rB(v * 4) + 0.3 * np.clip(-loc[:, 1] - 0.5, 0, 1))
    return mistura(c, bico, np.clip(1 - (bico_sup(v) - 0.02) / 0.05, 0, 1) * (loc[:, 1] < 0.25))


def sdf_mandibula(P):
    topo_boca = H[1] + BOCA_Y - 0.04
    d = flat(lambda q: capsule(q, J + (0, -0.1, -0.05), H + (0, BOCA_Y - 0.24, 1.5), 0.46, 0.17), P, J + (0, -0.2, 0.5), (0.8, 0.75, 1))
    d = smin(d, capsule(P, H + (0, BOCA_Y - 0.24, 1.42), H + (0, BOCA_Y - 0.1, 1.52), 0.09, 0.05), 0.05)   # ponta que sobe
    d = smin(d, ellipsoid(P, J + (0, -0.12, 0.0), (0.5, 0.26, 0.32)), 0.12)                          # garganta
    d = smax(d, P[..., 1] - topo_boca, 0.03)
    # mais estreito que o bico superior, para ficar por dentro dele
    d = smax(d, np.abs(P[..., 0]) - (0.55 - 0.33 * np.clip((P[..., 2] - J[2] - 0.2) / 1.0, 0, 1)), 0.04)
    return d + 0.008 * rA(P * 2)


def cor_mandibula(v, n):
    loc = v - H
    c = mistura(PELE_CLARA, VENTRE, 0.4)
    return mistura(c, mistura(BICO, BICO_ESCURO, 0.35), np.clip((loc[:, 2] - 0.75) * 5, 0, 1))


# ============================================================================= patas-coluna
def sdf_coxa(S0, K):
    def f(P):
        d = capsule(P, S0, K, 1.0, 0.82)
        d = smin(d, ellipsoid(P, S0 + (K - S0) * 0.35, (1.02, 1.1, 1.0)), 0.3)
        h, _ = seg_param(P, S0, K)
        d += 0.012 * np.abs(np.sin(h * np.linalg.norm(K - S0) * 6 + 2 * rB(P))) # dobras irregulares
        return d + 0.03 * rA(P * 1.2)
    return f


def sdf_canela(K, F):
    def f(P):
        d = capsule(P, K, F + (0, 0.35, 0), 0.82, 0.86)                   # coluna, alarga na base
        d = smin(d, ellipsoid(P, F + (0, 0.22, 0.05), (0.98, 0.34, 1.02)), 0.25)   # pé redondo
        for k in range(5):                                                 # unhas, como de elefante
            a = (k - 2) * 0.42
            u = F + np.array([np.sin(a) * 0.9, 0.12, np.cos(a) * 0.9 + 0.05])
            d = smin(d, ellipsoid(u, u, (0.16, 0.13, 0.12)) if False else ellipsoid(P, u, (0.17, 0.13, 0.13)), 0.05)
        h, _ = seg_param(P, K, F)
        d += 0.014 * np.abs(np.sin(h * np.linalg.norm(K - F) * 7 + 2.5 * rB(P))) * (h < 0.85)   # rugas da pele
        return d + 0.03 * rA(P * 1.2)
    return f


def cor_perna(F=None):
    def f(v, n):
        c = mistura(PELE_CLARA, FLANCO, 0.35 + 0.5 * rB(v * 1.6))
        c = np.where((rA(v * 1.8) > 0.45)[:, None], mistura(c, FLANCO_ESC, 0.35), c)
        if F is not None:
            for k in range(5):
                a = (k - 2) * 0.42
                u = F + np.array([np.sin(a) * 0.9, 0.12, np.cos(a) * 0.9 + 0.05])
                c = np.where((np.linalg.norm(v - u, axis=1) < 0.2)[:, None], UNHA, c)
        return c
    return f


def main():
    partes = {}
    print("corpo…")
    partes["Corpo"] = pintar(esculpir(sdf_corpo, (-4.6, 1.4, -8.0), (4.6, 7.0, 6.1), 0.055, 32000), cor_corpo)
    for i in range(3):
        a, b = CADEIA[i]
        lo, hi = np.minimum(a, b) - 1.5, np.maximum(a, b) + 1.5
        print(f"pescoço {i + 1}…")
        partes[f"Pescoco{i + 1}"] = pintar(esculpir(sdf_pescoco(i), lo, hi, 0.035, 11000), cor_pescoco(i))
    print("cabeça…")
    partes["Cabeca"] = pintar(esculpir(sdf_cabeca, H + (-1.0, -1.15, -1.2), H + (1.0, 1.4, 2.8), 0.02, 22000), cor_cabeca)
    partes["Mandibula"] = pintar(esculpir(sdf_mandibula, J + (-0.8, -0.75, -0.6), J + (0.8, 0.2, 1.5), 0.018, 5000), cor_mandibula)
    for nome, (S0, K, F) in PATAS.items():
        print("pata", nome, "…")
        lo, hi = np.minimum(S0, K) - 1.3, np.maximum(S0, K) + 1.3
        partes["Coxa" + nome] = pintar(esculpir(sdf_coxa(S0, K), lo, hi, 0.04, 6000), cor_perna())
        lo, hi = np.minimum(K, F) - np.array([1.3, 0.1, 1.3]), np.maximum(K, F) + np.array([1.3, 1.0, 1.4])
        partes["Canela" + nome] = pintar(esculpir(sdf_canela(K, F), lo, hi, 0.035, 8000), cor_perna(F))
    exportar(partes, os.path.join(SAIDA, "chulnogroth_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    tris = exportar(partes, os.path.join(SAIDA, "chulnogroth.glb"))
    print("OK -> modelos/saida/chulnogroth.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome:10s} centro=({c[0]:.3f},{c[1]:.3f},{c[2]:.3f}) tris={len(m.faces)}")


if __name__ == "__main__":
    main()
