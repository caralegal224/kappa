"""Gera o modelo 3D do Rafael (Ossipteroth, Comprimens archon) em peças animáveis.

Referências: lâminas do Dossiê de Kappa (Episódios II e VII): corpo verde-oliva com faixas
amarelo-esverdeadas e manchas escuras, cabeça colossal com crista sagital, bico em alicate
com ferro na queratina, espinhos no rosto e na frente da carapaça, olho amarelo.

Unidades em metros, frente para +Z, Y para cima. Origem no centro do corpo.
Rode:  python modelos/gerar_rafael.py  ->  modelos/saida/rafael.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar,
                      smax, smin, sphere, union)

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

# pivôs (os mesmos do jogo)
H0 = np.array([0.0, 0.18, 2.2])          # cabeça
J0 = H0 + np.array([0.0, -0.12, 0.15])   # mandíbula
FINS = {"NadadeiraFE": (-1, np.array([-1.05, -0.02, 0.85]), 1.0),
        "NadadeiraFD": (1, np.array([1.05, -0.02, 0.85]), 1.0),
        "NadadeiraTE": (-1, np.array([-1.05, -0.02, -1.05]), 0.66),
        "NadadeiraTD": (1, np.array([1.05, -0.02, -1.05]), 0.66)}
T0 = np.array([0.0, 0.0, -1.5])          # cauda

rA, rB = Ruido(seed=3, scale=6.0), Ruido(seed=8, scale=3.0)

# paleta (tirada das lâminas)
OLIVA = hexrgb("#3d4b28")
OLIVA_CLARO = hexrgb("#66773a")
FAIXA = hexrgb("#a8b84a")
MANCHA = hexrgb("#1d2716")
PELE = hexrgb("#3a5a4b")
PELE_CLARA = hexrgb("#7d8e68")
PLASTRAO = hexrgb("#8b8758")
ESPINHO = hexrgb("#b9ad72")
BICO = hexrgb("#262a2f")
BICO_BRILHO = hexrgb("#5f6b76")
OLHO = hexrgb("#d8c23c")
GARRA = hexrgb("#d8cdaa")


# ============================================================================= corpo
def topo_carapaca(x, z):
    yy = 1 - (x / 1.32) ** 2 - (z / 1.7) ** 2
    return 0.12 + 0.58 * np.sqrt(np.clip(yy, 0, 1))


def sdf_corpo(P):
    d = ellipsoid(P, (0, 0.12, 0), (1.32, 0.58, 1.7))
    d = smin(d, ellipsoid(P, (0, -0.08, 0.05), (1.2, 0.3, 1.5)), 0.15)
    # três quilhas de espinhos inclinados para trás
    for kx, h, r in ((-0.62, 0.24, 0.1), (0.0, 0.36, 0.14), (0.62, 0.24, 0.1)):
        for z in np.arange(-1.3, 1.26, 0.36):
            yy = 1 - (kx / 1.32) ** 2 - (z / 1.7) ** 2
            if yy <= 0.08:
                continue
            ys = 0.12 + 0.58 * np.sqrt(yy)
            base = np.array([kx, ys - 0.06, z])
            tip = np.array([kx * 1.05, ys + h, z - 0.16])
            d = smin(d, capsule(P, base, tip, r, 0.015), 0.06)
    # borda traseira serrilhada, como na tartaruga-aligátor
    for a in np.linspace(np.pi * 0.62, np.pi * 1.38, 11):
        rim = np.array([1.3 * np.sin(a), 0.1, 1.68 * np.cos(a)])
        out = rim + np.array([0.12 * np.sin(a), -0.02, 0.26 * np.cos(a)])
        d = smin(d, capsule(P, rim * 0.93, out, 0.12, 0.02), 0.05)
    # espinhos na frente da carapaça, apontando para a frente
    for a in np.linspace(-0.75, 0.75, 6):
        rim = np.array([1.2 * np.sin(a), 0.22, 1.55 * np.cos(a)])
        d = smin(d, capsule(P, rim, rim + np.array([0.1 * np.sin(a), 0.1, 0.3]), 0.08, 0.012), 0.04)
    # pescoço grosso como o de um touro, com dobras
    neck = capsule(P, (0, 0.08, 1.0), (0, 0.17, 2.0), 0.52, 0.45)
    neck += 0.018 * np.sin(P[..., 2] * 28) * (P[..., 2] > 1.2)
    d = smin(d, neck, 0.25)
    # ombros e quadris
    for sx in (-1, 1):
        d = smin(d, ellipsoid(P, (sx * 0.95, -0.02, 0.85), (0.35, 0.26, 0.32)), 0.2)
        d = smin(d, ellipsoid(P, (sx * 0.95, -0.04, -1.0), (0.3, 0.22, 0.28)), 0.2)
    # textura de placas: sulcos rasos entre escudos
    sulco = np.abs(np.sin(P[..., 0] * 4.3)) * np.abs(np.sin(P[..., 2] * 3.7))
    d += 0.012 * (sulco < 0.12) * (P[..., 1] > 0.25)
    d += 0.012 * rA(P)
    return d


def cor_corpo(v, n):
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    base = mistura(OLIVA, OLIVA_CLARO, 0.5 + 0.6 * rB(v))
    faixa = np.sin(z * 7.5 + x * 2.2 + 3.5 * rA(v) + 1.5 * rB(v * 2)) > 0.62
    c = np.where((faixa & (n[:, 1] > 0.15))[:, None], mistura(base, FAIXA, 0.75 + 0.2 * rB(v * 3)), base)
    c = np.where((rA(v * 1.7) > 0.42)[:, None], mistura(c, MANCHA, 0.8), c)
    c = np.where((rB(v * 4.1) > 0.6)[:, None], mistura(c, MANCHA, 0.55), c)
    acima = y - topo_carapaca(x, z)
    c = np.where(((acima > 0.07) & (z < 1.45))[:, None], mistura(c, ESPINHO, np.clip((acima - 0.07) * 5, 0, 1)), c)
    pescoco = (z > 1.25) & (np.abs(x) < 0.7)
    pele = mistura(PELE, PELE_CLARA, (n[:, 1] < -0.3) * 0.8 + 0.25 * rB(v))
    t = np.clip((z - 1.3) / 0.45, 0, 1) * (np.abs(x) < 0.75)
    c = mistura(c, pele, t)
    ventre = (y < -0.12) & ~pescoco
    c = np.where(ventre[:, None], mistura(PLASTRAO, OLIVA, 0.3 * rB(v) + 0.2), c)
    return c


# ============================================================================= cabeça
OLHOS = [H0 + np.array([sx * 0.45, 0.24, 0.42]) for sx in (-1, 1)]


def sdf_cabeca(P):
    """Crânio colossal e triangular: largo atrás (músculos), afunilando até o bico."""
    parts = [
        ellipsoid(P, H0 + (0, 0.1, -0.05), (0.68, 0.42, 0.66)),                # crânio, achatado no topo
        flat(lambda q: capsule(q, H0 + (0, 0.1, 0.3), H0 + (0, 0.0, 0.92), 0.48, 0.22), P, H0 + (0, 0.05, 0.6), (0.85, 1, 1)),  # focinho
        flat(lambda q: capsule(q, H0 + (0, 0.46, 0.38), H0 + (0, 0.72, -0.62), 0.09, 0.045), P, H0 + (0, 0.6, 0), (0.55, 1, 1)),  # crista sagital
        ellipsoid(P, H0 + (0.47, -0.06, -0.2), (0.26, 0.34, 0.52)),            # músculos da mandíbula
        ellipsoid(P, H0 + (-0.47, -0.06, -0.2), (0.26, 0.34, 0.52)),
        capsule(P, H0 + (0.44, 0.36, 0.22), H0 + (0.3, 0.36, 0.7), 0.1, 0.06),  # sobrancelhas
        capsule(P, H0 + (-0.44, 0.36, 0.22), H0 + (-0.3, 0.36, 0.7), 0.1, 0.06),
    ]
    d = union(parts, 0.12)
    # bico superior em gancho, grande, como um alicate
    bico = flat(lambda q: capsule(q, H0 + (0, 0.02, 0.82), H0 + (0, -0.12, 1.28), 0.24, 0.09), P, H0 + (0, -0.05, 1.05), (0.8, 1, 1))
    gancho = capsule(P, H0 + (0, -0.1, 1.26), H0 + (0, -0.42, 1.34), 0.1, 0.025)
    d = smin(d, smin(bico, gancho, 0.07), 0.08)
    # espinhos no rosto, numa linha que vai do olho para trás
    for sx in (-1, 1):
        for k in range(5):
            b = H0 + np.array([sx * (0.5 + 0.02 * k), 0.12 - k * 0.04, 0.25 - k * 0.17])
            d = smin(d, capsule(P, b, b + np.array([sx * 0.2, 0.05, -0.13]), 0.06, 0.01), 0.035)
    # órbitas e olhos
    for o in OLHOS:
        d = smax(d, -sphere(P, o, 0.085), 0.025)
        d = smin(d, sphere(P, o, 0.062), 0.008)
    # espaço da boca (onde encaixa a mandíbula)
    d = smax(d, -flat(lambda q: capsule(q, H0 + (0, -0.33, 0.15), H0 + (0, -0.32, 1.12), 0.22, 0.08), P, H0, (0.9, 0.7, 1)), 0.04)
    d += 0.008 * rA(P * 2)
    return d


def cor_cabeca(v, n):
    loc = v - H0
    c = mistura(PELE, OLIVA_CLARO, 0.35 + 0.5 * rB(v))
    c = np.where((rA(v * 2.2) > 0.45)[:, None], mistura(c, MANCHA, 0.7), c)
    for o in OLHOS:
        dist = np.linalg.norm(v - o, axis=1)
        c = np.where((dist < 0.24)[:, None], mistura(c, MANCHA, 1 - dist / 0.24 + 0.3), c)   # máscara escura
        c = np.where((dist < 0.068)[:, None], OLHO, c)
        c = np.where((dist < 0.068)[:, None] & (np.abs(loc[:, 1] - 0.24) < 0.022)[:, None] & (np.abs(np.abs(loc[:, 0]) - 0.505) < 0.025)[:, None], MANCHA, c)
    bico = (loc[:, 2] > 0.78) & (loc[:, 1] < 0.25)
    c = np.where(bico[:, None], mistura(BICO, BICO_BRILHO, np.clip(n[:, 1], 0, 1) * 0.8), c)
    crista = loc[:, 1] > 0.5
    c = np.where(crista[:, None], mistura(c, OLIVA, 0.6), c)
    return c


# ============================================================================= mandíbula
def sdf_mandibula(P):
    d = flat(lambda q: capsule(q, H0 + (0, -0.24, 0.15), H0 + (0, -0.34, 1.15), 0.3, 0.08), P, H0 + (0, -0.28, 0.65), (0.85, 0.6, 1))
    d = smin(d, capsule(P, H0 + (0, -0.32, 1.12), H0 + (0, -0.2, 1.22), 0.07, 0.025), 0.04)   # ponta virada
    d = smin(d, ellipsoid(P, H0 + (0, -0.2, 0.05), (0.42, 0.18, 0.3)), 0.1)
    return d + 0.006 * rA(P * 2)


def cor_mandibula(v, n):
    loc = v - H0
    c = mistura(PELE, PELE_CLARA, 0.4)
    bico = loc[:, 2] > 0.6
    return np.where(bico[:, None], mistura(BICO, BICO_BRILHO, np.clip(n[:, 1], 0, 1) * 0.6 + 0.1), c)


# ============================================================================= nadadeiras
def sdf_nadadeira(sx, F, L):
    def f(P):
        q = P.copy()
        d = capsule(q, F, F + np.array([sx * 0.4, -0.05, 0.05]) * L, 0.24 * L, 0.22 * L)
        remo = flat(lambda r: capsule(r, F + np.array([sx * 0.35, -0.05, 0.06]) * L, F + np.array([sx * 1.12, -0.1, -0.05]) * L, 0.42 * L, 0.24 * L),
                    q, F + np.array([sx * 0.75, -0.07, 0.0]) * L, (1, 0.3, 1))
        d = smin(d, remo, 0.12 * L)
        for k in range(3):   # garras curvas herdadas da tartaruga-aligátor
            b = F + np.array([sx * 1.2, -0.1, -0.2 + k * 0.17]) * L
            d = smin(d, capsule(q, b, b + np.array([sx * 0.2, -0.06, 0.06]) * L, 0.045 * L, 0.008), 0.025)
        return d + 0.006 * rA(P * 2)
    return f


def cor_nadadeira(F, L):
    def f(v, n):
        c = mistura(PELE, OLIVA, 0.3 + 0.5 * rB(v))
        c = np.where((rA(v * 2) > 0.5)[:, None], mistura(c, MANCHA, 0.6), c)
        ponta = np.abs(v[:, 0] - F[0]) > 1.27 * L
        return np.where(ponta[:, None], GARRA, c)
    return f


# ============================================================================= cauda
def sdf_cauda(P):
    d = capsule(P, T0, T0 + (0, -0.12, -1.75), 0.34, 0.04)
    for k in range(7):
        # cada espinho nasce na superfície da cauda (antes os de trás ficavam acima dela, soltos no ar)
        u = (0.15 + k * 0.22) / 1.75                      # fração do comprimento da cauda
        cy, rc = T0[1] - 0.12 * u, 0.34 - 0.30 * u          # centro e raio da cauda nesse ponto
        z = T0[2] - 0.15 - k * 0.22
        h = 0.07 + 0.11 * (1 - k / 7)                       # espinhos menores para a ponta
        e = 0.07 - k * 0.006
        base = (0, cy + rc * 0.8, z)
        d = smin(d, capsule(P, base, (0, cy + rc + h, z - 0.1), e, 0.01), 0.04)
    return d + 0.006 * rA(P * 2)


def cor_cauda(v, n):
    c = mistura(PELE, OLIVA, 0.4 + 0.4 * rB(v))
    u = np.clip((T0[2] - v[:, 2]) / 1.75, 0, 1)
    sup = T0[1] - 0.12 * u + (0.34 - 0.30 * u) * 0.95          # acima disto, só os espinhos
    return np.where((v[:, 1] > sup)[:, None], mistura(c, ESPINHO, 0.5), c)


def main():
    partes = {}
    print("corpo…")
    partes["Corpo"] = pintar(esculpir(sdf_corpo, (-1.85, -0.55, -2.05), (1.85, 1.2, 2.2), 0.024, 34000), cor_corpo)
    print("cabeça…")
    partes["Cabeca"] = pintar(esculpir(sdf_cabeca, H0 + (-1.0, -0.65, -0.95), H0 + (1.0, 0.95, 1.55), 0.013, 18000), cor_cabeca)
    print("mandíbula…")
    partes["Mandibula"] = pintar(esculpir(sdf_mandibula, H0 + (-0.55, -0.65, -0.3), H0 + (0.55, 0.0, 1.4), 0.012, 4000), cor_mandibula)
    for nome, (sx, F, L) in FINS.items():
        print(nome + "…")
        lo = F + np.array([min(0, sx * 1.6), -0.4, -0.65]) * L
        hi = F + np.array([max(0, sx * 1.6), 0.35, 0.65]) * L
        lo, hi = np.minimum(lo, hi), np.maximum(lo, hi)
        partes[nome] = pintar(esculpir(sdf_nadadeira(sx, F, L), lo, hi, 0.018 * L, 3500), cor_nadadeira(F, L))
    print("cauda…")
    partes["Cauda"] = pintar(esculpir(sdf_cauda, T0 + (-0.45, -0.45, -1.9), T0 + (0.45, 0.6, 0.4), 0.015, 4000), cor_cauda)
    tris = exportar(partes, os.path.join(SAIDA, "rafael.glb"))
    exportar(partes, os.path.join(SAIDA, "rafael_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/rafael.glb", tris, "triângulos")


if __name__ == "__main__":
    main()
