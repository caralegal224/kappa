"""Gera as carcaças do campo de carcaças do túmulo verde (Dossiê de Kappa, Episódios V a VII).

Na floração podre, o leito vira um campo de carcaças: presas blindadas e segmentadas que o Glorm
força com o bico, e que depois a Gulmar e o Blundrith limpam. Três variações, no mesmo arquivo:
  Carcaca1: uma Cúpula-do-lodo morta, virada de costas, com o domo rachado e as patas encolhidas;
  Carcaca2: uma carapaça segmentada de Triops desmontando (escudo, anéis do abdômen soltos, cauda);
  Carcaca3: o casco velho de uma tartaruga, aberto, com as costelas, vértebras e o crânio.
Cores de coisa morta: placas desbotadas, ossos pálidos, manchas escuras de podridão e lodo verde.

Unidades em metros, Y para cima, apoiadas no chão (y = 0). Cada variação é uma peça; o jogo escolhe
uma por carcaça e apaga as outras duas.
Rode:  python modelos/gerar_carcacas.py  ->  modelos/saida/carcacas.glb (web) e carcacas_roblox.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar, smax, smin,
                      sphere, union)

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

rA, rB, rC = Ruido(seed=401, scale=4.0), Ruido(seed=402, scale=1.5), Ruido(seed=403, scale=18.0)
PLACA = hexrgb("#8e8a74")
PLACA_CLARA = hexrgb("#b9b398")
OSSO = hexrgb("#d6cfb4")
OSSO_ESC = hexrgb("#9c9278")
PODRE = hexrgb("#3b3326")
LODO = hexrgb("#5d6b3a")
CARNE = hexrgb("#6e4a3e")


def morto(v, n, base, claro):
    """Desbotado por cima, podre por baixo, com lodo e manchas escuras."""
    c = mistura(base, claro, 0.3 + 0.5 * rB(v * 2))
    c = mistura(c, LODO, np.clip(rA(v * 1.3) * 1.6 - 0.2, 0, 0.7))
    c = mistura(c, PODRE, np.clip(-n[:, 1], 0, 1) * 0.6 + np.clip(rC(v) - 0.45, 0, 1) * 1.5)
    return c


# ============================================================================= 1: Cúpula virada
def sdf_cupula(P):
    # domo de costas: casca grossa, oca por dentro, a abertura virada para cima
    d = ellipsoid(P, (0, 0.62, 0), (1.0, 0.62, 1.25))
    d = smax(d, -ellipsoid(P, (0, 0.62, 0), (0.88, 0.52, 1.12)), 0.03)
    d = smax(d, P[..., 1] - 0.62, 0.04)                                        # só a metade de baixo: o domo invertido
    # rachaduras: sulcos fundos no casco
    rach = np.abs(np.sin(P[..., 0] * 3.1 + 2.0 * rB(P))) < 0.07
    d += 0.05 * rach
    # um pedaço do casco quebrado, caído ao lado
    d = smin(d, flat(lambda q: ellipsoid(q, (1.25, 0.06, 0.5), (0.45, 0.2, 0.35)), P, (1.25, 0.06, 0.5), (1, 0.4, 1)), 0.02)
    # patas encolhidas sobre o ventre (para cima)
    for k in range(6):
        z = 0.5 - k * 0.2
        for sx in (-1, 1):
            b = np.array([sx * 0.55, 0.62, z])
            d = smin(d, capsule(P, b, b + (sx * 0.12, 0.22, 0.02), 0.035, 0.018), 0.02)
            d = smin(d, capsule(P, b + (sx * 0.12, 0.22, 0.02), b + (sx * -0.05, 0.32, 0.05), 0.018, 0.01), 0.01)
    # restos do ventre, já abertos pelo bico do Glorm
    d = smin(d, ellipsoid(P, (0.1, 0.5, -0.2), (0.45, 0.14, 0.55)), 0.06)
    return d + 0.01 * rA(P * 2)


def cor_cupula(v, n):
    c = morto(v, n, PLACA, PLACA_CLARA)
    dentro = (v[:, 1] > 0.4) & (np.abs(v[:, 0]) < 0.7) & (np.abs(v[:, 2]) < 0.9)
    return np.where(dentro[:, None], mistura(CARNE, PODRE, 0.4 + 0.4 * rB(v * 3)), c)


# ============================================================================= 2: Triops desmontando
def sdf_triops(P):
    # o escudo largo, de lado e meio enterrado
    d = flat(lambda q: ellipsoid(q, (0, 0.25, 0.4), (0.95, 0.3, 0.85)), P, (0, 0.25, 0.4), (1, 0.6, 1))
    d = smax(d, -ellipsoid(P, (0, 0.1, 0.4), (0.82, 0.26, 0.74)), 0.03)        # oco
    d = smax(d, -(P[..., 1] - 0.02), 0.03)
    d = smin(d, sphere(P, (0.25, 0.32, 0.9), 0.06), 0.02)                      # olho seco
    d = smin(d, sphere(P, (-0.25, 0.32, 0.9), 0.06), 0.02)
    # anéis do abdômen, soltos e desalinhados
    for k in range(6):
        z = -0.5 - k * 0.24
        x = 0.12 * np.sin(k * 1.7) + 0.05 * k
        r = 0.38 - k * 0.045
        a = 0.3 * np.sin(k * 2.3)
        c = np.array([x, r * 0.55, z])
        d = smin(d, flat(lambda q: capsule(q, c + (-r * np.cos(a), 0, r * np.sin(a) * 0.3), c + (r * np.cos(a), 0, -r * np.sin(a) * 0.3), 0.12, 0.1), P, c, (1, 0.55, 1)), 0.03)
    # cauda com os cercos
    t0 = np.array([0.4, 0.08, -2.0])
    d = smin(d, capsule(P, t0, t0 + (0.15, 0.0, -0.45), 0.06, 0.03), 0.02)
    for sx in (-1, 1):
        d = smin(d, capsule(P, t0 + (0.15, 0.0, -0.45), t0 + (0.15 + sx * 0.2, 0.02, -1.1), 0.025, 0.008), 0.01)
    # pernas soltas espalhadas
    for k in range(5):
        b = np.array([0.9 - k * 0.45, 0.04, -0.3 + 0.35 * np.sin(k * 3.1)])
        d = smin(d, capsule(P, b, b + (0.25 * np.cos(k), 0.02, 0.25 * np.sin(k)), 0.022, 0.012), 0.01)
    return d + 0.008 * rA(P * 2)


def cor_triops(v, n):
    return morto(v, n, hexrgb("#7d8c84"), hexrgb("#b4bdac"))


# ============================================================================= 3: casco velho de tartaruga
def sdf_casco(P):
    # metade do casco, emborcada e aberta, com as costelas por dentro
    d = ellipsoid(P, (0, 0.0, 0), (1.15, 0.7, 1.45))
    d = smax(d, -ellipsoid(P, (0, 0.0, 0), (1.05, 0.6, 1.35)), 0.03)
    d = smax(d, -P[..., 1] + 0.0, 0.03)
    d = smax(d, P[..., 0] - 0.55 + 0.25 * np.sin(P[..., 2] * 2.5), 0.05)        # quebrado de um lado
    # escudos marcados
    sul = np.minimum(np.abs(np.sin(P[..., 0] * 3.0)), np.abs(np.sin(P[..., 2] * 2.6)))
    d += 0.02 * np.clip(1 - sul / 0.1, 0, 1)
    # vértebras ao longo do meio e costelas que descem
    for k in range(9):
        z = 1.1 - k * 0.27
        c = np.array([0, 0.6 - 0.05 * abs(k - 4) * 0.4, z])
        d = smin(d, sphere(P, c, 0.07), 0.03)
        for sx in (-1, 1):
            if sx > 0 and k % 3 == 0:
                continue
            e = np.array([sx * 0.85, 0.28, z - 0.05])
            d = smin(d, capsule(P, c, (c + e) / 2 + (0, 0.12, 0), 0.03, 0.026), 0.015)
            d = smin(d, capsule(P, (c + e) / 2 + (0, 0.12, 0), e, 0.026, 0.02), 0.015)
    # o crânio caído à frente, e um osso comprido
    d = smin(d, ellipsoid(P, (0.9, 0.16, 1.75), (0.22, 0.17, 0.3)), 0.02)
    d = smax(d, -sphere(P, (1.08, 0.22, 1.8), 0.07), 0.01)
    d = smin(d, capsule(P, (-1.3, 0.05, 0.6), (-1.0, 0.05, 1.4), 0.045, 0.04), 0.01)
    d = smin(d, sphere(P, (-1.3, 0.06, 0.6), 0.07), 0.01)
    d = smin(d, sphere(P, (-1.0, 0.06, 1.4), 0.065), 0.01)
    return d + 0.008 * rA(P * 2)


def cor_casco(v, n):
    c = morto(v, n, hexrgb("#5e5a3e"), hexrgb("#8a8457"))
    dentro = (v[:, 0] / 1.06) ** 2 + (v[:, 1] / 0.62) ** 2 + (v[:, 2] / 1.36) ** 2 < 1.0       # costelas, vértebras, face interna
    osso = dentro | (v[:, 2] > 1.45) | (v[:, 0] < -1.2)                                    # e o crânio e o osso soltos
    return np.where(osso[:, None], mistura(OSSO, OSSO_ESC, 0.3 + 0.4 * rB(v * 4)), c)


def main():
    partes = {}
    print("cúpula…")
    partes["Carcaca1"] = pintar(esculpir(sdf_cupula, (-1.15, -0.1, -1.4), (1.8, 1.05, 1.4), 0.016, 9000), cor_cupula)
    print("triops…")
    partes["Carcaca2"] = pintar(esculpir(sdf_triops, (-1.2, -0.1, -3.4), (1.3, 0.7, 1.4), 0.014, 9000), cor_triops)
    print("casco…")
    partes["Carcaca3"] = pintar(esculpir(sdf_casco, (-1.5, -0.1, -1.6), (1.3, 0.85, 2.15), 0.016, 9000), cor_casco)
    tris = exportar(partes, os.path.join(SAIDA, "carcacas.glb"))
    exportar(partes, os.path.join(SAIDA, "carcacas_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/carcacas.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        print(f"  {nome}: {b[0].round(2)} {b[1].round(2)}")


if __name__ == "__main__":
    main()
