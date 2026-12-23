"""Gera as monarcas da Grande Revoada (Episódio I): borboletas leves, em seis cores.

O dossiê: "várias cores na mesma nuvem (laranja, rosa, azul, verde, roxo). Várias espécies migram juntas, e a
cor serve para reconhecer a própria espécie". Cada monarca tem o desenho da monarca da Terra: asa anterior
pontuda e posterior arredondada, nervuras e borda pretas, pontinhos brancos na borda. Poucos triângulos
(~350 por borboleta), porque a nuvem tem dezenas delas.
Unidades em metros (envergadura de 0,4 m: maior que a real, para se ver de longe); frente para +Z.
Peças por cor k (1 a 6): Corpo_k, AsaE_k, AsaD_k.
Rode:  python modelos/gerar_monarcas.py  ->  modelos/saida/monarcas.glb (web) e monarcas_roblox.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import exportar, hexrgb, mistura
from gerar_soberana import Malha, tubo

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

CORES = ["#e8801e", "#e86fa6", "#4f86e6", "#4fbf6a", "#9a5ad0", "#f2b33a"]
PRETO = hexrgb("#17120e")
BRANCO = hexrgb("#f4f0e6")
SPAN = 0.2                                  # meia envergadura


def contorno(u):
    """Bordas da frente e de trás da asa (z) ao longo da envergadura u (0 na raiz, 1 na ponta)."""
    frente = 0.03 + 0.09 * u - 0.13 * u ** 5                         # a ponta da anterior se curva para trás
    lobo = np.sin(np.pi * np.clip(u / 0.8, 0, 1)) ** 0.7                 # a posterior, larga e redonda no meio
    corda = 0.05 + 0.15 * lobo + 0.04 * (1 - u)
    return frente, frente - corda


def asa(M, lado, base):
    nu, nv = 9, 6
    us = np.linspace(0, 1, nu)
    vs = np.linspace(0, 1, nv)
    verts, cores, idx = [], [], {}
    for i, u in enumerate(us):
        f, t = contorno(u)
        for j, v in enumerate(vs):
            x = lado * u * SPAN
            z = f + (t - f) * v
            y = 0.012 * u * u                                            # leve diedro
            borda = (u > 0.86) or (v < 0.1) or (v > 0.88)
            nervura = (j in (2, 4) and u > 0.15) or (i in (3, 6) and 0.1 < v < 0.9)
            c = PRETO if (borda or nervura) else base
            if borda and (i + 2 * j) % 3 == 0 and 0.3 < u < 0.95:
                c = BRANCO                                               # pontinhos brancos na borda
            idx[(i, j)] = len(verts)
            verts.append((x, y, z))
            cores.append(c)
    faces = []
    for i in range(nu - 1):
        for j in range(nv - 1):
            a, b, c, d = idx[(i, j)], idx[(i + 1, j)], idx[(i, j + 1)], idx[(i + 1, j + 1)]
            q = [[a, b, c], [b, d, c]]
            if lado < 0:
                q = [[a, c, b], [b, c, d]]
            faces += q
            faces += [[f[0], f[2], f[1]] for f in q]                    # o verso (asa fina, dos dois lados)
    M.add(verts, faces, cores)


def main():
    partes = {}
    for k, hx in enumerate(CORES, start=1):
        base = hexrgb(hx)
        corpo = Malha()
        pts = np.array([[0, 0, 0.07], [0, 0.002, 0.03], [0, 0.0, -0.02], [0, -0.004, -0.07]])
        tubo(corpo, pts, [0.01, 0.014, 0.012, 0.006], lambda t, a, p: PRETO if t < 0.3 else mistura(PRETO, base, 0.15), lados=6)
        for sx in (-1, 1):                                               # antenas
            tubo(corpo, np.array([[0, 0.004, 0.075], [sx * 0.02, 0.02, 0.11], [sx * 0.03, 0.03, 0.13]]), [0.0025, 0.002, 0.004],
                 lambda t, a, p: PRETO, lados=3)
        e, d = Malha(), Malha()
        asa(e, -1, base)
        asa(d, 1, base)
        partes[f"Corpo_{k}"] = corpo.trimesh()
        partes[f"AsaE_{k}"] = e.trimesh()
        partes[f"AsaD_{k}"] = d.trimesh()
    tris = exportar(partes, os.path.join(SAIDA, "monarcas.glb"))
    exportar(partes, os.path.join(SAIDA, "monarcas_roblox.glb"), roblox=True)
    print("OK -> modelos/saida/monarcas.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}), tris={len(m.faces)}")


if __name__ == "__main__":
    main()
