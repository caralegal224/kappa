"""Gera o modelo 3D do Broadthrell (Threllichthys laticarpa) em peças animáveis.

Referências: lâminas do Dossiê de Kappa (Episódio VI): um Triops nadador de corpo largo, o
"Threll-peixe". Escudo alto e largo, turquesa, com borda vermelho-ferrugem; uma "face" cor de
ferrugem com três olhos; franjas de patas em pente sob o corpo; três pares de remos largos e
pontudos; abdômen segmentado e cauda bifurcada em dois lobos, cor de ferrugem.
Cerca de 1,05 m do focinho à ponta da cauda.

Unidades em metros, frente para +Z, Y para cima.
Peças: Escudo, Remo1E..Remo3D (três pares), FranjaE, FranjaD, Abdomen1, Abdomen2 (com a cauda).
Rode:  python modelos/gerar_broadthrell.py  ->  modelos/saida/broadthrell.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar,
                      smax, smin, sphere, union)

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

A1 = np.array([0.0, -0.01, -0.26])    # pivô do abdômen 1
A2 = np.array([0.0, -0.01, -0.5])     # pivô do abdômen 2 + cauda
# remos: (nome, lado, base, escala)
REMOS = []
for k, (z, esc) in enumerate([(0.08, 1.35), (-0.07, 1.18), (-0.21, 1.0)]):
    for sx, lado in ((-1, "E"), (1, "D")):
        REMOS.append((f"Remo{k + 1}{lado}", sx, np.array([sx * 0.13, -0.06, z]), esc))
FRANJA = {"FranjaE": -1, "FranjaD": 1}   # pivô em (sx*0.07, -0.1, 0.02)

rA = Ruido(seed=41, scale=60.0)
rB = Ruido(seed=42, scale=25.0)
rC = Ruido(seed=43, scale=160.0)

TURQ = hexrgb("#2fb0a4")
TURQ_CLARO = hexrgb("#68d6c2")
TURQ_ESC = hexrgb("#1d7f7a")
BORDA = hexrgb("#b3452f")
FERRUGEM = hexrgb("#b8683a")
FERRUGEM_ESC = hexrgb("#7f3f26")
LARANJA = hexrgb("#cf7a3c")
VENTRE = hexrgb("#c9a27a")
OLHO = hexrgb("#0c0d0f")
OLHOS = [np.array([-0.065, 0.115, 0.535]), np.array([0.065, 0.115, 0.535]), np.array([0.0, 0.165, 0.515])]


# ============================================================================= escudo, cabeça e tórax
def sdf_escudo(P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    d = ellipsoid(P, (0, 0.05, 0.24), (0.33, 0.165, 0.33))                  # escudo alto e largo
    d = smax(d, -(y + 0.035), 0.03)                                        # base aberta (cobre o corpo)
    d = smin(d, ellipsoid(P, (0, -0.025, 0.24), (0.35, 0.03, 0.35)), 0.03) # aba da borda
    d = smax(d, -capsule(P, (0, -0.02, -0.16), (0, -0.02, -0.04), 0.09), 0.03)   # entalhe traseiro
    d = smin(d, capsule(P, (0, 0.21, 0.42), (0, 0.22, 0.02), 0.012, 0.006), 0.02)   # quilha
    d = smin(d, ellipsoid(P, (0, 0.02, 0.47), (0.16, 0.12, 0.09)), 0.07)  # "face" frontal arredondada
    d = smin(d, ellipsoid(P, (0, -0.04, 0.05), (0.15, 0.09, 0.34)), 0.05) # tórax sob o escudo
    for o in OLHOS:
        d = smax(d, -sphere(P, o, 0.036), 0.012)
        d = smin(d, sphere(P, o, 0.03), 0.006)
    d += 0.003 * np.abs(np.sin((z + 0.02) * 30)) * (y < -0.03) * (np.abs(x) < 0.15)  # segmentos do tórax
    return d + 0.003 * rA(P) + 0.0012 * rC(P)


def cor_escudo(v, n):
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    c = mistura(TURQ, TURQ_CLARO, np.clip(0.2 + 2.5 * (y - 0.05) + 0.35 * rB(v), 0, 1))
    c = np.where((rA(v) > 0.3)[:, None], mistura(c, TURQ_ESC, 0.6), c)
    c = np.where((rA(v * 1.9) > 0.45)[:, None], mistura(c, FERRUGEM, 0.45), c)        # manchas de ferrugem
    r = np.sqrt((x / 0.33) ** 2 + ((z - 0.24) / 0.33) ** 2)
    c = np.where(((r > 0.88) & (y < 0.06))[:, None], mistura(c, BORDA, 0.85), c)     # borda vermelha
    leque = (np.abs(np.sin(np.arctan2(x, z - 0.1) * 9)) < 0.08) & (y > 0.1)
    c = np.where(leque[:, None], mistura(c, TURQ_ESC, 0.5), c)                         # sulcos em leque (pintados)
    face = np.clip((z - 0.47) * 18, 0, 1) * np.clip((0.2 - y) * 8, 0, 1)
    c = mistura(c, mistura(FERRUGEM, LARANJA, 0.3 + 0.4 * rB(v * 2)), face)            # face cor de ferrugem
    c = np.where((n[:, 1] < -0.35)[:, None], mistura(VENTRE, FERRUGEM, 0.3 + 0.3 * rB(v)), c)
    for o in OLHOS:
        dist = np.linalg.norm(v - o, axis=1)
        c = np.where((dist < 0.033)[:, None], OLHO, c)
        c = np.where((dist < 0.033)[:, None] & (np.linalg.norm(v - o - np.array([0.008, 0.012, 0.022]), axis=1) < 0.009)[:, None], hexrgb("#d8e8e0"), c)   # brilho
    return c


# ============================================================================= remos largos e pontudos
def remo_pts(sx, base, esc):
    tip = base + np.array([sx * 0.3, -0.07, -0.13]) * esc
    return base, tip


def sdf_remo(sx, base, esc):
    a, tip = remo_pts(sx, base, esc)
    def f(P):
        d = flat(lambda q: capsule(q, a, tip, 0.05 * esc, 0.012 * esc), P, (a + tip) / 2, (1, 0.22, 1))
        d = smin(d, flat(lambda q: ellipsoid(q, a + (tip - a) * 0.45, (0.1 * esc, 0.1 * esc, 0.1 * esc)), P,
                         a + (tip - a) * 0.45, (1, 0.2, 0.62)), 0.02)                 # lâmina oval
        d = smin(d, capsule(P, a - np.array([sx * 0.03, 0, 0]), a, 0.035 * esc), 0.02)   # base
        h = np.clip(((P - a) @ (tip - a)) / ((tip - a) @ (tip - a)), 0, 1)
        d += 0.002 * (np.abs(np.sin(h * 40)) < 0.15)                                   # nervuras
        return d + 0.001 * rC(P)
    return f


def cor_remo(sx, base, esc):
    a, tip = remo_pts(sx, base, esc)
    def f(v, n):
        h = np.clip(((v - a) @ (tip - a)) / ((tip - a) @ (tip - a)), 0, 1)
        c = mistura(TURQ, TURQ_CLARO, 0.2 + 0.5 * rB(v * 2))
        c = mistura(c, BORDA, np.clip(0.75 - h * 3, 0, 0.75))                           # base avermelhada
        c = np.where((h > 0.75)[:, None], mistura(c, FERRUGEM, 0.55), c)               # ponta cor de ferrugem
        c = np.where((rA(v * 2) > 0.4)[:, None], mistura(c, TURQ_ESC, 0.45), c)
        return c
    return f


# ============================================================================= franjas de patas em pente
def lamelas(sx):
    o = np.array([sx * 0.07, -0.1, 0.02])
    out = []
    for k in range(8):
        z = 0.2 - k * 0.055
        b = np.array([sx * 0.07, -0.1 + 0.01 * k * 0.3, z])
        out.append((b, b + np.array([sx * 0.06, -0.07, -0.03])))
    return o, out


def sdf_franja(sx):
    def f(P):
        _, ls = lamelas(sx)
        ds = []
        for b, e in ls:
            m = (b + e) / 2
            lam = flat(lambda q: capsule(q, b, e, 0.022, 0.012), P, m, (1, 1, 0.3))   # lamela fina
            dente = np.abs(np.sin(np.linalg.norm(P - b, axis=-1) * 120)) * 0.004      # borda em pente
            ds.append(lam + dente)
        return union(ds, 0.006)
    return f


def cor_franja(v, n):
    return mistura(TURQ_CLARO, TURQ, 0.3 + 0.4 * rB(v * 3))


# ============================================================================= abdômen segmentado e cauda bifurcada
def sdf_abd1(P):
    z = P[..., 2]
    d = flat(lambda q: capsule(q, A1 + (0, 0, 0.05), A2, 0.12, 0.09), P, (A1 + A2) / 2, (1, 0.6, 1))
    d -= 0.006 * np.abs(np.sin((z - A1[2]) * 40))                                      # placas
    for k, zz in enumerate((-0.32, -0.41)):                                            # espinhos laterais
        for sx in (-1, 1):
            d = smin(d, capsule(P, (sx * 0.08, 0, zz), (sx * 0.12, -0.01, zz - 0.04), 0.012, 0.003), 0.01)
    return d + 0.0015 * rC(P)


def cauda_pts(sx):
    b = np.array([sx * 0.025, -0.01, -0.72])
    t = np.array([sx * 0.22, 0.0, -0.97])
    return b, t


def sdf_abd2(P):
    z = P[..., 2]
    d = flat(lambda q: capsule(q, A2 + (0, 0, 0.03), (0, -0.01, -0.73), 0.09, 0.05), P, (A2 + np.array([0, -0.01, -0.73])) / 2, (1, 0.62, 1))
    d -= 0.005 * np.abs(np.sin((z - A2[2]) * 42)) * (z > -0.7)
    for sx in (-1, 1):
        b, t = cauda_pts(sx)
        lobo = flat(lambda q: capsule(q, b, t, 0.05, 0.01), P, (b + t) / 2, (1, 0.2, 1))
        lobo = smin(lobo, flat(lambda q: ellipsoid(q, b + (t - b) * 0.4, (0.085, 0.085, 0.085)), P, b + (t - b) * 0.4, (1, 0.18, 0.75)), 0.02)
        d = smin(d, lobo, 0.025)
    return d + 0.0015 * rC(P)


def cor_abd(v, n):
    x, z = v[:, 0], v[:, 2]
    c = mistura(FERRUGEM, LARANJA, 0.25 + 0.5 * rB(v))
    c = np.where((rA(v * 1.4) > 0.3)[:, None], mistura(c, TURQ, 0.55), c)              # manchas turquesa
    sulco = np.abs(np.sin((z - A1[2]) * 40)) < 0.2
    c = np.where(sulco[:, None], mistura(c, FERRUGEM_ESC, 0.6), c)
    lobo = z < -0.72
    c = np.where(lobo[:, None], mistura(LARANJA, BORDA, np.clip((np.abs(x) - 0.1) * 6, 0, 0.8)), c)
    c = np.where((n[:, 1] < -0.5)[:, None], mistura(c, VENTRE, 0.5), c)
    return c


def main():
    partes = {}
    print("escudo…")
    partes["Escudo"] = pintar(esculpir(sdf_escudo, (-0.4, -0.18, -0.35), (0.4, 0.28, 0.62), 0.0038, 10000), cor_escudo)
    for nome, sx, base, esc in REMOS:
        a, tip = remo_pts(sx, base, esc)
        lo = np.minimum(a, tip) - 0.1
        hi = np.maximum(a, tip) + 0.1
        print(nome, "…")
        partes[nome] = pintar(esculpir(sdf_remo(sx, base, esc), lo, hi, 0.003, 1500), cor_remo(sx, base, esc))
    for nome, sx in FRANJA.items():
        lo, hi = np.array([min(0, sx * 0.2), -0.24, -0.32]), np.array([max(0, sx * 0.18), -0.05, 0.25])
        partes[nome] = pintar(esculpir(sdf_franja(sx), lo, hi, 0.0022, 1500), cor_franja)
    print("abdômen e cauda…")
    partes["Abdomen1"] = pintar(esculpir(sdf_abd1, (-0.17, -0.1, -0.56), (0.17, 0.1, -0.18), 0.003, 3000), cor_abd)
    partes["Abdomen2"] = pintar(esculpir(sdf_abd2, (-0.26, -0.08, -1.05), (0.26, 0.08, -0.44), 0.003, 4000), cor_abd)
    tris = exportar(partes, os.path.join(SAIDA, "broadthrell.glb"))
    exportar(partes, os.path.join(SAIDA, "broadthrell_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/broadthrell.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f'  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}),')


if __name__ == "__main__":
    main()
