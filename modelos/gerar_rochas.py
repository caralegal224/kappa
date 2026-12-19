"""Gera as rochas do rio Merbos (cinco variações), esculpidas e fechadas por todos os lados.

As rochas da loja do Roblox tinham faces faltando: de alguns ângulos ficavam "metade invisíveis".
Estas são superfícies fechadas (campo de distância), com faces para fora, então se veem de qualquer lado.
Cada variação é uma peça do mesmo modelo; o jogo as separa e escala pela altura.
Unidades em metros (cerca de 1 m de altura), base em y = 0.
Rode:  python modelos/gerar_rochas.py  ->  modelos/saida/rochas.glb (web) e rochas_roblox.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import Ruido, ellipsoid, esculpir, exportar, hexrgb, mistura, pintar, smax, smin

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

PEDRA = hexrgb("#6f6a60")
PEDRA_CLARA = hexrgb("#9a9486")
PEDRA_ESC = hexrgb("#3f3b35")
MUSGO = hexrgb("#4f6a2c")
MUSGO_CLARO = hexrgb("#7b8f3a")
LIMO = hexrgb("#3b4a2a")


def rocha(seed, raios, cortes, inclin):
    rg = np.random.default_rng(seed)
    r1, r2 = Ruido(seed=seed, scale=2.2), Ruido(seed=seed + 50, scale=6.0)
    planos = []
    for _ in range(cortes):                                   # facetas: cortes planos de pedra lascada
        a, e = rg.uniform(0, 2 * np.pi), rg.uniform(-0.2, 1.0)
        n = np.array([np.cos(a) * np.cos(e), np.sin(e), np.sin(a) * np.cos(e)])
        planos.append((n, rg.uniform(0.3, 0.5)))

    def sdf(P):
        q = P - np.array([0, raios[1] * 0.85, 0])
        c, s = np.cos(inclin), np.sin(inclin)
        q = np.stack([q[..., 0] * c - q[..., 1] * s, q[..., 0] * s + q[..., 1] * c, q[..., 2]], -1)
        d = ellipsoid(q, (0, 0, 0), raios)
        for n, k in planos:
            d = smax(d, q @ n - k * float(np.dot(np.abs(n), raios)), 0.025)
        d = d + 0.1 * r1(P) + 0.03 * r2(P)
        return smax(d, -P[..., 1], 0.03)                     # base plana, para assentar no leito

    def cor(v, n):
        c = mistura(PEDRA, PEDRA_CLARA, np.clip(0.5 + 0.8 * r2(v * 1.5), 0, 1))
        c = mistura(c, PEDRA_ESC, np.clip(0.6 - v[:, 1] * 1.5, 0, 0.6))          # úmida e escura embaixo
        topo = np.clip((n[:, 1] - 0.45) * 2.5, 0, 1) * np.clip(0.4 + r1(v * 2), 0, 1)
        musgo = mistura(MUSGO, MUSGO_CLARO, np.clip(0.5 + r2(v * 3), 0, 1))
        c = mistura(c, musgo, np.clip(topo * 1.3, 0, 0.95))
        return mistura(c, LIMO, np.clip(0.25 - v[:, 1], 0, 0.25))

    m = np.array(raios) * 1.25 + 0.15
    return esculpir(sdf, (-m[0], -0.05, -m[2]), (m[0], raios[1] * 2.2 + 0.1, m[2]), 0.028, 900), cor


def main():
    formas = [
        (11, (0.75, 0.5, 0.6), 6, 0.1),     # bloco arredondado
        (23, (0.95, 0.38, 0.7), 5, -0.08),  # laje achatada
        (37, (0.5, 0.6, 0.48), 6, 0.18),    # pedra alta e lascada
        (41, (0.7, 0.45, 0.45), 5, 0.0),    # seixo alongado
        (53, (0.6, 0.55, 0.65), 7, -0.15),  # bloco facetado
    ]
    partes = {}
    for i, (seed, raios, cortes, inc) in enumerate(formas):
        malha, cor = rocha(seed, raios, cortes, inc)
        partes[f"Rocha{i + 1}"] = pintar(malha, cor)
    tris = exportar(partes, os.path.join(SAIDA, "rochas.glb"))
    exportar(partes, os.path.join(SAIDA, "rochas_roblox.glb"), roblox=True)
    print("OK -> modelos/saida/rochas.glb", tris, "triângulos")
    for nome, m in partes.items():
        print(f"  {nome}: fechada={m.is_watertight} tris={len(m.faces)} tamanho={np.round(m.extents, 2)}")


if __name__ == "__main__":
    main()
