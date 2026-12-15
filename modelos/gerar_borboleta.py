"""Gera as borboletas Chelonoriptera (três espécies) em peças animáveis: corpo e as duas asas.

Referências: Dossiê de Kappa (Episódio III, "O ecossistema do Nohu"). As Chelonoriptera vivem no topo
da carapaça do Nohu: põem ovos nas fendas do casco e as lagartas comem musgos e algas; os adultos tomam
o néctar das orquídeas Carapaxantha. Em Mybos, as borboletas são gigantes, do tamanho de pássaros.
  Jadelight (C. chlorosipha): verde-jade, nervuras escuras, pintas claras;
  Cobalt Petalwisp (C. cyanopteron): azul-cobalto que escurece nas bordas, manchas brancas como pétalas,
    asas de trás com caudas longas;
  Burnished Skipper (C. pyrroteca): cobre polido, asas curtas e fortes, bordas escuras.

Envergadura de ~0,7 m. Unidades em metros, frente para +Z, Y para cima, asas abertas no plano XZ.
Peças, para cada espécie (sufixo _jade, _cobalto, _cobre): Corpo, AsaE e AsaD (asa da frente e de trás
juntas, com a raiz junto ao corpo: o jogo gira cada asa em torno do eixo do corpo).
Rode:  python modelos/gerar_borboleta.py  ->  modelos/saida/borboleta.glb (web) e borboleta_roblox.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, hexrgb, mistura, pintar, smin, sphere, union)
from gerar_soberana import Malha, bezier, superficie, tubo

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)
rA = Ruido(seed=501, scale=30.0)

ESPECIES = {
    "jade": dict(base=hexrgb("#1f8a5a"), claro=hexrgb("#7fe0a8"), borda=hexrgb("#0d2a1e"), pinta=hexrgb("#e8f2a0"),
                 corpo=hexrgb("#24332a"), escala=1.0, cauda=0.0, curta=1.0),
    "cobalto": dict(base=hexrgb("#1f4fc8"), claro=hexrgb("#5d8cf0"), borda=hexrgb("#0b1230"), pinta=hexrgb("#f4f6ff"),
                    corpo=hexrgb("#1a1d33"), escala=1.08, cauda=0.16, curta=1.0),
    "cobre": dict(base=hexrgb("#b5602a"), claro=hexrgb("#e8a35a"), borda=hexrgb("#2e170c"), pinta=hexrgb("#f6d8a0"),
                  corpo=hexrgb("#3a2416"), escala=0.85, cauda=0.0, curta=0.78),
}


def contorno(u, frente, curta):
    """Meia-largura da asa ao longo da envergadura u (0 na raiz, 1 na ponta)."""
    if frente:
        return (0.06 + 0.12 * np.sin(np.pi * np.clip(u * 0.85 + 0.1, 0, 1)) ** 0.8) * curta
    return (0.05 + 0.13 * np.sin(np.pi * np.clip(u * 0.95, 0, 1)) ** 0.6) * curta


def asa(M, sx, esp):
    """Asa de um lado: a da frente (inclinada para a frente) e a de trás, como duas superfícies finas."""
    c = ESPECIES[esp]
    k = c["escala"]
    for frente in (True, False):
        U, Vn = 16, 9
        u = np.linspace(0, 1, U)[:, None]
        v = np.linspace(-1, 1, Vn)[None, :]
        span = (0.36 if frente else 0.27) * k * c["curta"] ** 0.3
        ang = np.radians(20 if frente else -38)                        # direção da envergadura (no plano)
        dx, dz = np.cos(ang), np.sin(ang)
        meia = contorno(u, frente, c["curta"]) * k
        x = sx * (0.025 + u * span * dx - v * meia * dz * 0.6)
        z = (0.03 if frente else -0.03) + u * span * dz + v * meia * (dx if frente else 1.0) * 0.9
        y = 0.01 * np.sin(np.pi * u) + 0.006 * v                      # leve arqueado
        if not frente and c["cauda"] > 0:                              # cauda da asa de trás (Petalwisp)
            ext = np.clip((u - 0.55) / 0.45, 0, 1) * np.clip(-v, 0, 1) ** 3
            z = z - ext * c["cauda"] * 1.1
            x = x + sx * ext * c["cauda"] * 0.4
        P = np.stack([x + 0 * v, y + 0 * v, z + 0 * u], axis=-1)
        # cor: base que clareia no meio, borda escura, nervuras e pintas
        rel = np.abs(v) + 0 * u
        cor = mistura(c["base"], c["claro"], np.clip(0.6 - np.abs(u - 0.45) * 1.2, 0, 1) * (1 - rel) * np.ones_like(rel))
        borda = np.clip((np.maximum(u, rel) - 0.82) / 0.12, 0, 1)
        cor = mistura(cor, c["borda"], borda)
        nerv = (np.abs(np.sin((rel * 3.5 + u * 0.4) * np.pi)) < 0.12) & (u > 0.15)
        cor = np.where(nerv[..., None], mistura(cor, c["borda"], 0.7), cor)
        for pu, pv in ((0.78, 0.35), (0.86, -0.1), (0.7, -0.5)) if frente else ((0.6, 0.2),):
            d = np.sqrt((u - pu) ** 2 + ((v - pv) * 0.35) ** 2)
            cor = np.where((d < 0.06)[..., None], c["pinta"], cor)
        superficie(M, P, cor, esp=0.004)


def sdf_corpo(esp):
    k = ESPECIES[esp]["escala"]
    def f(P):
        d = union([
            ellipsoid(P, (0, 0, 0.03), (0.032, 0.03, 0.06)),                  # tórax peludo
            capsule(P, (0, -0.002, -0.02), (0, -0.01, -0.2 * k), 0.026, 0.01),   # abdômen
            sphere(P, (0, 0.004, 0.095), 0.024),                             # cabeça
        ], 0.015)
        for sx in (-1, 1):
            d = smin(d, sphere(P, (sx * 0.017, 0.01, 0.105), 0.012), 0.004)  # olhos
        return d + 0.002 * rA(P)
    return f


def cor_corpo(esp):
    c = ESPECIES[esp]
    def f(v, n):
        cor = mistura(c["corpo"], c["base"], 0.25 + 0.3 * rA(v))
        aneis = np.abs(np.sin(v[:, 2] * 90)) < 0.3
        cor = np.where((aneis & (v[:, 2] < -0.03))[:, None], mistura(cor, c["claro"], 0.4), cor)
        olho = (np.abs(np.abs(v[:, 0]) - 0.017) < 0.012) & (v[:, 2] > 0.095)
        return np.where(olho[:, None], hexrgb("#0a0a0a"), cor)
    return f


def antenas(M, esp):
    c = ESPECIES[esp]
    for sx in (-1, 1):
        pts = bezier([[sx * 0.008, 0.02, 0.11], [sx * 0.03, 0.06, 0.16], [sx * 0.06, 0.07, 0.2]], 8)
        tubo(M, pts, np.linspace(0.003, 0.0045, 8), lambda t, a, p: c["corpo"], lados=4)


def main():
    partes = {}
    for esp in ESPECIES:
        corpo = pintar(esculpir(sdf_corpo(esp), (-0.07, -0.06, -0.26), (0.07, 0.06, 0.14), 0.0035, 1500), cor_corpo(esp))
        Ma = Malha()
        antenas(Ma, esp)
        import trimesh
        partes["Corpo_" + esp] = trimesh.util.concatenate([corpo, Ma.trimesh()])
        for nome, sx in (("AsaE", -1), ("AsaD", 1)):
            M = Malha()
            asa(M, sx, esp)
            partes[f"{nome}_{esp}"] = M.trimesh()
    tris = exportar(partes, os.path.join(SAIDA, "borboleta.glb"))
    exportar(partes, os.path.join(SAIDA, "borboleta_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/borboleta.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}), tris={len(m.faces)}")


if __name__ == "__main__":
    main()
