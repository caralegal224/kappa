"""Gera o modelo 3D da Cúpula-do-lodo em peças animáveis.

Referências: lâmina "Blindado de fundo" do Dossiê de Kappa (Episódio II) e o ícone do diagrama da
radiação dos Triops. "Corpo maciço em domo; trituram matéria vegetal. Um Triops que virou
tartaruga." Domo liso e alto, cinza-esverdeado com reflexos azul-petróleo, borda clara rente ao
chão; a frente é alta e quase reta, com olhos pequenos e ovais (dois compostos e dois ocelos); o
dorso desce numa rampa longa até a traseira; calombos ao longo da quilha; antenas longas em
chicote; uma cauda curta e pontuda sai de baixo do domo, com dois cercos finos.

Unidades em metros, frente para +Z, Y para cima, base no chão (y = 0). Cerca de 2,2 m de domo.
Peças: Domo, Cauda, AntenasE, AntenasD e oito patas de cada lado, PataE1..PataE8 e PataD1..PataD8
(cada uma com o pivô na base, para andarem em onda, uma depois da outra).
Rode:  python modelos/gerar_cupula.py  ->  modelos/saida/cupula.glb (web) e cupula_roblox.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar,
                      smax, smin, sphere, union)

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

CAUDA_P = np.array([0.0, 0.18, -0.98])          # pivô da cauda
ANT_P = {"AntenasE": -1, "AntenasD": 1}           # pivô em (sx*0.3, 0.2, 0.9)
PATAS_P = {"PatasE": -1, "PatasD": 1}             # pivô em (sx*0.72, 0.1, 0)

rA = Ruido(seed=71, scale=5.0)
rB = Ruido(seed=72, scale=2.2)
rC = Ruido(seed=73, scale=30.0)

DOMO = hexrgb("#59645e")
DOMO_CLARO = hexrgb("#88968b")
PETROLEO = hexrgb("#3f7c7a")
MALVA = hexrgb("#6c5f63")
BORDA = hexrgb("#c2c08c")
OLHO = hexrgb("#b9a874")
PUPILA = hexrgb("#262318")
CALO = hexrgb("#8f8667")
VENTRE = hexrgb("#7d7660")
CAUDA_C = hexrgb("#5d6058")
PONTA = hexrgb("#b99c68")
ANTENA = hexrgb("#d6d39c")

OLHOS = [(np.array([sx * 0.21, 0.58, 0.93]), 0.075) for sx in (-1, 1)] + \
        [(np.array([sx * 0.085, 0.44, 0.99]), 0.045) for sx in (-1, 1)]
CALOS = [np.array([0.0, 0.0, z]) for z in (0.42, 0.12, -0.2, -0.5)]


def topo_y(x, z):
    """Altura aproximada da superfície do domo (para pousar calombos)."""
    a = 1 - (x / 0.84) ** 2 - ((z - 0.1) / 1.02) ** 2
    return 0.05 + 1.0 * np.sqrt(np.clip(a, 0, 1))


# ============================================================================= domo
def sdf_domo(P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    d = ellipsoid(P, (0, 0.05, 0.1), (0.84, 1.0, 1.02))                   # cúpula alta (frente)
    d = smin(d, ellipsoid(P, (0, 0.05, -0.38), (0.78, 0.74, 0.86)), 0.25)  # rampa traseira longa
    d = smax(d, (z - 0.98) * 1.0, 0.12)                                    # frente quase reta
    d = smax(d, -(y - 0.06), 0.03)                                         # base plana
    d = smin(d, ellipsoid(P, (0, 0.085, -0.05), (0.9, 0.05, 1.18)), 0.05)  # borda fina rente ao chão
    # anéis de crescimento, rasos, paralelos à borda
    r = np.sqrt((x / 0.84) ** 2 + ((z + 0.05) / 1.1) ** 2)
    d += 0.004 * (np.abs(np.sin(r * 26)) < 0.18) * (y > 0.2)
    # calombos na quilha e alguns laterais
    for c in CALOS:
        cy = topo_y(0.0, c[2])
        d = smin(d, sphere(P, (0, cy - 0.01, c[2]), 0.055), 0.03)
    for sx in (-1, 1):
        for z0 in (0.2, -0.35):
            cy = topo_y(sx * 0.42, z0)
            d = smin(d, sphere(P, (sx * 0.42, cy - 0.015, z0), 0.04), 0.025)
    # olhos ovais em pequenas órbitas na face
    for o, rr in OLHOS:                                                    # olhos salientes, ovais
        d = smin(d, flat(lambda q: sphere(q, o + np.array([0, 0, rr * 0.35]), rr), P, o, (1.25, 0.8, 0.9)), 0.012)
    # boca: uma fenda baixa na face e a franja do ventre (onde ficam as patas)
    d = smax(d, -flat(lambda q: capsule(q, (-0.18, 0.12, 1.0), (0.18, 0.12, 1.0), 0.05), P, (0, 0.12, 1.0), (1, 0.5, 1)), 0.02)
    return d + 0.006 * rA(P) + 0.002 * rC(P)


def cor_domo(v, n):
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    c = mistura(DOMO, DOMO_CLARO, np.clip(0.2 + 0.5 * rB(v) + 0.3 * (y - 0.4), 0, 1))
    c = np.where((rA(v * 0.9) > 0.38)[:, None], mistura(c, PETROLEO, 0.3), c)     # reflexos azul-petróleo, discretos
    c = np.where((rA(v * 1.3 + 7) > 0.35)[:, None], mistura(c, MALVA, 0.35), c)   # leve malva
    r = np.sqrt((x / 0.84) ** 2 + ((z + 0.05) / 1.1) ** 2)
    c = np.where((np.abs(np.sin(r * 26)) < 0.18)[:, None] & (y > 0.2)[:, None], mistura(c, DOMO, 0.4), c)
    c = mistura(c, BORDA, np.clip((0.17 - y) * 12, 0, 0.75)[:] * (n[:, 1] < 0.85))   # borda clara, em degradê
    c = np.where((n[:, 1] < -0.5)[:, None], VENTRE, c)
    for cc in CALOS:
        cy = topo_y(0.0, cc[2])
        c = np.where((np.linalg.norm(v - np.array([0, cy, cc[2]]), axis=1) < 0.07)[:, None], CALO, c)
    for sx in (-1, 1):
        for z0 in (0.2, -0.35):
            cy = topo_y(sx * 0.42, z0)
            c = np.where((np.linalg.norm(v - np.array([sx * 0.42, cy, z0]), axis=1) < 0.055)[:, None], CALO, c)
    for o, rr in OLHOS:
        dist = np.linalg.norm(v - o, axis=1)
        c = np.where((dist < rr * 1.3)[:, None], OLHO, c)
        frente = (v - o) @ np.array([np.sign(o[0]) * 0.3, 0.1, 0.95])
        c = np.where(((dist < rr * 1.3) & (frente > rr * 0.5))[:, None], PUPILA, c)
    return c


# ============================================================================= cauda e cercos
def sdf_cauda(P):
    z = P[..., 2]
    d = flat(lambda q: capsule(q, CAUDA_P + (0, 0, 0.1), (0, 0.13, -1.5), 0.2, 0.045), P, CAUDA_P, (1, 0.7, 1))
    d -= 0.008 * np.abs(np.sin((z - CAUDA_P[2]) * 30)) * (z < -1.0)            # segmentos
    for sx in (-1, 1):                                                           # cercos em chicote
        a = np.array([sx * 0.02, 0.14, -1.48])
        m = np.array([sx * 0.12, 0.42, -1.72])
        e = np.array([sx * 0.2, 0.74, -1.86])
        d = smin(d, capsule(P, a, m, 0.016, 0.011), 0.01)
        d = smin(d, capsule(P, m, e, 0.011, 0.006), 0.005)
    return d + 0.002 * rC(P)


def cor_cauda(v, n):
    z = v[:, 2]
    c = mistura(CAUDA_C, DOMO_CLARO, 0.2 + 0.3 * rB(v * 2))
    c = mistura(c, PONTA, np.clip((-z - 1.25) * 4, 0, 1))                       # ponta clara
    c = np.where((np.abs(np.sin((z - CAUDA_P[2]) * 30)) < 0.2)[:, None] & (z < -1.0)[:, None], mistura(c, CAUDA_C, 0.6), c)
    cerco = v[:, 1] > 0.3
    return np.where(cerco[:, None], ANTENA, c)


# ============================================================================= antenas (duas de cada lado)
def antenas(sx):
    b = np.array([sx * 0.3, 0.2, 0.9])
    frente = [b, b + np.array([sx * 0.35, 0.02, 0.45]), b + np.array([sx * 0.7, -0.08, 0.85]), b + np.array([sx * 0.95, -0.15, 1.15])]
    atras = [b + np.array([0, 0.03, 0]), b + np.array([sx * 0.25, 0.45, 0.25]), b + np.array([sx * 0.45, 0.85, 0.05]), b + np.array([sx * 0.62, 1.05, -0.3])]
    return b, [frente, atras]


def bezier(pts, n=10):
    p0, p1, p2, p3 = pts
    t = np.linspace(0, 1, n)[:, None]
    return (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t ** 2 * p2 + t ** 3 * p3


def sdf_antenas(sx):
    def f(P):
        b, linhas = antenas(sx)
        d = sphere(P, b, 0.035)
        for pts in linhas:
            cur = bezier(pts)
            rs = np.linspace(0.02, 0.007, len(cur))
            for k in range(len(cur) - 1):
                d = np.minimum(d, capsule(P, cur[k], cur[k + 1], rs[k], rs[k + 1]))
        return d
    return f


def cor_antenas(v, n):
    return mistura(ANTENA, VENTRE, 0.2 + 0.3 * rC(v))


# ============================================================================= franja de patas sob a borda
def patas(sx):
    out = []
    for k in range(8):
        z = 0.62 - k * 0.17
        a = np.array([sx * 0.74, 0.07, z])
        out.append((a, a + np.array([sx * 0.16, -0.04, -0.05])))
    return out


def sdf_patas(sx):
    def f(P):
        ds = []
        for a, e in patas(sx):
            m = (a + e) / 2
            ds.append(flat(lambda q: capsule(q, a, e, 0.035, 0.02), P, m, (1, 0.45, 1)))
        return union(ds, 0.01)
    return f


def cor_patas(v, n):
    return mistura(VENTRE, PONTA, 0.3 + 0.3 * rB(v * 3))


def main():
    partes = {}
    print("domo…")
    partes["Domo"] = pintar(esculpir(sdf_domo, (-1.0, -0.02, -1.3), (1.0, 1.12, 1.15), 0.011, 15000), cor_domo)
    print("cauda…")
    partes["Cauda"] = pintar(esculpir(sdf_cauda, (-0.4, -0.05, -1.95), (0.4, 0.85, -0.7), 0.006, 4000), cor_cauda)
    for nome, sx in ANT_P.items():
        lo = np.array([min(0.0, sx * 1.35), -0.05, 0.6])
        hi = np.array([max(0.0, sx * 1.35), 1.35, 2.15])
        lo[0], hi[0] = min(lo[0], hi[0]), max(lo[0], hi[0])
        partes[nome] = pintar(esculpir(sdf_antenas(sx), lo, hi, 0.006, 2200), cor_antenas)
    for lado, sx in (("E", -1), ("D", 1)):
        for k, (a, e) in enumerate(patas(sx)):
            m = (a + e) / 2
            def sdf(P, a=a, e=e, m=m):
                return flat(lambda q: capsule(q, a, e, 0.035, 0.02), P, m, (1, 0.45, 1))
            lo, hi = np.minimum(a, e) - 0.06, np.maximum(a, e) + 0.06
            partes[f"Pata{lado}{k + 1}"] = pintar(esculpir(sdf, lo, hi, 0.005, 300), cor_patas)
    tris = exportar(partes, os.path.join(SAIDA, "cupula.glb"))
    exportar(partes, os.path.join(SAIDA, "cupula_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/cupula.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}),")


if __name__ == "__main__":
    main()
