"""Tufos de capim leves para espalhar pela planície (no lugar do capim da loja, pesado e de tamanho incerto).

Três variações num modelo (Capim1 verde, Capim2 verde-amarelado, Capim3 seco), cada uma uma só peça com
poucas folhas finas (dupla face): ~60 triângulos. Altura de 1 m; o jogo define o tamanho exato de cada tufo.
Rode:  python modelos/gerar_capim.py  ->  modelos/saida/capim.glb (web) e capim_roblox.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import exportar, hexrgb, mistura
from gerar_soberana import Malha

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
VAR = [("Capim1", "#3f5e22", "#7f9a3c"), ("Capim2", "#55682a", "#b5a65a"), ("Capim3", "#7b6a40", "#c8b582")]


def tufo(seed, base, ponta):
    rng = np.random.default_rng(seed)
    M = Malha()
    for k in range(7):
        a = k / 7 * 2 * np.pi + rng.uniform(-0.3, 0.3)
        incl = rng.uniform(0.15, 0.5)
        h = rng.uniform(0.6, 1.0)
        w = rng.uniform(0.035, 0.06)
        d = np.array([np.cos(a), 0, np.sin(a)])
        lado = np.array([-np.sin(a), 0, np.cos(a)])
        pts = []
        for t in np.linspace(0, 1, 4):
            c = d * (incl * t * t * h) + np.array([0, h * t, 0]) + d * 0.04
            pts.append((c - lado * w * (1 - t), c + lado * w * (1 - t) + 1e-4 * lado))
        verts, cores, faces = [], [], []
        for i, (p, q) in enumerate(pts):
            t = i / 3
            verts += [p, q]
            cores += [mistura(hexrgb(base), hexrgb(ponta), t)] * 2
        for i in range(3):
            a0, b0, a1, b1 = 2 * i, 2 * i + 1, 2 * i + 2, 2 * i + 3
            faces += [[a0, a1, b0], [b0, a1, b1], [a0, b0, a1], [b0, b1, a1]]
        M.add(verts, faces, cores)
    return M.trimesh()


def main():
    partes = {n: tufo(i + 5, b, p) for i, (n, b, p) in enumerate(VAR)}
    tris = exportar(partes, os.path.join(SAIDA, "capim.glb"))
    exportar(partes, os.path.join(SAIDA, "capim_roblox.glb"), roblox=True)
    print("OK", tris, "triângulos", {n: len(m.faces) for n, m in partes.items()})


if __name__ == "__main__":
    main()
