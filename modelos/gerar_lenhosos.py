"""Gera os modelos 3D da taboa lenhosa e do junco lenhoso (o taboal lenhoso de Kappa).

Referências: Dossiê de Kappa ("Plantas — Juncos e taboas" e a lâmina "Taboal lenhoso"). Os caules
ficaram grossos e fortes, e as raízes penetram fundo na terra macia: os taboais lenhosos são o mais
perto de uma floresta que Kappa tem em terra. Na lâmina: troncos lisos bege-acinzentados que
esverdeiam para cima, folhas em fita que saem do alto do tronco e arqueiam, espigas de taboa
marrom-avermelhadas em hastes laterais, e juncos com plumas de sementes cor de palha que pendem.

Unidades em metros, Y para cima, a base do tronco em y = 0 (as raízes descem um pouco abaixo).
Cada planta tem três peças: Tronco (com as raízes), Folhas, e Espigas (taboa) ou Plumas (junco).
Rode:  python modelos/gerar_lenhosos.py  ->  modelos/saida/taboa_lenhosa(.glb|_roblox.glb)
                                             e modelos/saida/junco_lenhoso(.glb|_roblox.glb)
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import exportar, hexrgb, mistura
from gerar_soberana import Malha, bezier, superficie, tubo

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

CASCA = hexrgb("#bcae86")
CASCA_ESC = hexrgb("#7f7253")
CASCA_VERDE = hexrgb("#8f9a5c")
LAMA = hexrgb("#5c4a33")
FOLHA = hexrgb("#5f7f34")
FOLHA_CLARA = hexrgb("#9cbc52")
FOLHA_SECA = hexrgb("#b7a35c")
ESPIGA = hexrgb("#6e2e1f")
ESPIGA_CLARA = hexrgb("#8e4a2c")
HASTE = hexrgb("#8a8a4a")
PALHA = hexrgb("#d2b978")
PALHA_ESC = hexrgb("#9c8350")


def cor_tronco(rng, altura):
    def f(t, a, p):
        y = p[1]
        c = mistura(CASCA, CASCA_VERDE, np.clip((y / altura - 0.45) * 1.6, 0, 1))
        c = mistura(c, CASCA_ESC, np.clip(0.55 - y * 0.9, 0, 0.65))                  # escurece rente ao chão
        c = mistura(c, LAMA, np.clip(-y * 3, 0, 0.8))
        listra = 0.5 + 0.5 * np.sin(a * 5 + y * 0.7 + rng.uniform(0, 0.3))         # estrias verticais
        return mistura(c, CASCA_ESC, 0.18 * listra)
    return f


def tronco(M, rng, altura, raio, curva):
    """Tronco com a base alargada e raízes que entram no chão."""
    n = 26
    topo = np.array([curva[0], altura, curva[1]])
    meio = np.array([curva[0] * 0.25, altura * 0.5, curva[1] * 0.25])
    pts = bezier([[0, -0.4, 0], [0, altura * 0.2, 0], meio, topo], n)
    y = pts[:, 1] / altura
    r = raio * (1.0 - 0.62 * np.clip(y, 0, 1) ** 0.9) * (1 + 0.55 * np.exp(-np.clip(pts[:, 1], 0, None) * 2.2))
    r *= 1 + 0.03 * np.sin(y * 31)                                                    # nós suaves do caule
    tubo(M, pts, r, cor_tronco(rng, altura), lados=11)
    for k in range(5):                                                                # raízes-escora
        a = k / 5 * 2 * np.pi + rng.uniform(-0.3, 0.3)
        d = np.array([np.cos(a), 0, np.sin(a)])
        p = bezier([[0, 0.7, 0] + d * raio * 0.6, d * raio * 1.3 + [0, 0.35, 0], d * raio * 2.4 + [0, -0.05, 0], d * raio * 2.9 + [0, -0.35, 0]], 9)
        tubo(M, p, np.linspace(raio * 0.42, raio * 0.12, 9), cor_tronco(rng, altura), lados=7)
    return pts


def ponto_tronco(pts, h):
    i = int(np.clip(np.searchsorted(pts[:, 1], h), 1, len(pts) - 1))
    return pts[i]


def fita(M, rng, base, direcao, L, W, queda, seca=0.0):
    """Folha em fita: estreita, comprida, arqueando para fora e caindo na ponta."""
    direcao = direcao / np.linalg.norm(direcao)
    lado = np.cross(direcao, [0, 1, 0])
    if np.linalg.norm(lado) < 1e-4:
        lado = np.array([1.0, 0, 0])
    lado /= np.linalg.norm(lado)
    cima = np.cross(lado, direcao)
    U, Vn = 12, 4
    u = np.linspace(0, 1, U)[:, None]
    v = np.linspace(-1, 1, Vn)[None, :]
    w = W * (1 - u ** 3) * (0.55 + 0.45 * np.sin(np.pi * np.clip(u * 1.2, 0, 1)))
    P = (base + direcao * (u * L)[..., None] + lado * (v * w)[..., None]
         + cima * (-np.abs(v) * w * 0.35)[..., None]
         + np.array([0, -1.0, 0]) * (queda * u ** 2.2)[..., None])
    c = mistura(FOLHA, FOLHA_CLARA, np.clip(0.3 + 0.5 * u + rng.uniform(-0.15, 0.15), 0, 1) * np.ones_like(v))
    c = mistura(c, FOLHA_SECA, np.clip((u - 0.65) * 3 * seca, 0, 0.8) * np.ones_like(v))
    c = np.where((np.abs(v) < 0.2)[..., None] * np.ones_like(c, bool), mistura(c, FOLHA_CLARA, 0.35), c)
    superficie(M, P, c, esp=0.01)


def folhas(M, rng, pts, altura, n, h0, h1, Lmin, Lmax, W):
    for k in range(n):
        h = rng.uniform(h0, h1) * altura
        base = ponto_tronco(pts, h)
        a = k / n * 2 * np.pi * 2.6 + rng.uniform(-0.4, 0.4)
        sobe = rng.uniform(0.6, 1.6)
        d = np.array([np.cos(a), sobe, np.sin(a)])
        L = rng.uniform(Lmin, Lmax)
        fita(M, rng, base, d, L, W * rng.uniform(0.8, 1.2), queda=L * rng.uniform(0.35, 0.7), seca=rng.uniform(0, 1))


def taboa():
    rng = np.random.default_rng(31)
    altura = 10.0
    Mt, Mf, Me = Malha(), Malha(), Malha()
    pts = tronco(Mt, rng, altura, 0.36, (0.35, -0.2))
    folhas(Mf, rng, pts, altura, 24, 0.5, 0.97, 2.4, 4.4, 0.21)
    topo = pts[-1]
    # espigas: hastes laterais com a espiga de taboa (marrom-avermelhada) quase na ponta
    for k in range(7):
        h = rng.uniform(0.5, 0.92) * altura
        b = ponto_tronco(pts, h)
        a = rng.uniform(0, 2 * np.pi)
        d = np.array([np.cos(a), 0, np.sin(a)])
        haste = bezier([b, b + d * 0.35 + [0, 0.25, 0], b + d * 0.6 + [0, 0.9, 0], b + d * 0.7 + [0, 1.5, 0]], 8)
        tubo(Me, haste, np.linspace(0.05, 0.025, 8), lambda t, a_, p: HASTE, lados=5)
        e0 = haste[-1] - (haste[-1] - haste[-2]) * 2
        esp = bezier([e0, e0 + [d[0] * 0.05, 0.35, d[2] * 0.05], e0 + [d[0] * 0.08, 0.75, d[2] * 0.08]], 8)
        raio = 0.13 * np.sin(np.linspace(0.25, np.pi - 0.25, 8)) ** 0.5
        tubo(Me, esp, raio, lambda t, a_, p: mistura(ESPIGA, ESPIGA_CLARA, 0.3 + 0.4 * np.sin(a_ * 3 + t * 9) ** 2), lados=8)
        tubo(Me, bezier([esp[-1], esp[-1] + [0, 0.45, 0]], 4), np.linspace(0.02, 0.006, 4), lambda t, a_, p: HASTE, lados=4)
    # a espiga do alto, no topo do tronco
    esp = bezier([topo + [0, -0.2, 0], topo + [0.03, 0.5, 0], topo + [0.05, 1.1, 0]], 9)
    tubo(Me, esp, 0.2 * np.sin(np.linspace(0.25, np.pi - 0.25, 9)) ** 0.5, lambda t, a_, p: mistura(ESPIGA, ESPIGA_CLARA, 0.35), lados=9)
    return {"Tronco": Mt.trimesh(), "Folhas": Mf.trimesh(), "Espigas": Me.trimesh()}


def junco():
    rng = np.random.default_rng(47)
    altura = 9.0
    Mt, Mf, Mp = Malha(), Malha(), Malha()
    pts = tronco(Mt, rng, altura, 0.27, (-0.45, 0.3))
    folhas(Mf, rng, pts, altura, 9, 0.35, 0.8, 1.6, 2.8, 0.12)
    topo = pts[-1]
    # coroa: hastes finas que saem do topo em leque e pendem, cada uma com uma pluma de sementes cor de palha
    for k in range(13):
        a = k / 13 * 2 * np.pi + rng.uniform(-0.2, 0.2)
        d = np.array([np.cos(a), 0, np.sin(a)])
        L = rng.uniform(1.2, 2.0)
        sobe = rng.uniform(0.6, 1.1)
        haste = bezier([topo, topo + d * L * 0.3 + [0, sobe, 0], topo + d * L * 0.8 + [0, sobe * 0.9, 0], topo + d * L + [0, sobe * 0.2, 0]], 9)
        tubo(Mp, haste, np.linspace(0.04, 0.015, 9), lambda t, a_, p: mistura(HASTE, PALHA, t), lados=4)
        # pluma: tufo de fios curtos e caídos, em volta do fim da haste
        fim = haste[-1]
        for j in range(7):
            b = rng.uniform(0, 2 * np.pi)
            e = np.array([np.cos(b), 0, np.sin(b)])
            fio = bezier([fim, fim + e * 0.18 + d * 0.15 + [0, -0.05, 0], fim + e * 0.3 + d * 0.2 + [0, -0.5, 0]], 6)
            tubo(Mp, fio, np.linspace(0.05, 0.012, 6), lambda t, a_, p: mistura(PALHA, PALHA_ESC, 0.2 + 0.5 * t), lados=4)
    return {"Tronco": Mt.trimesh(), "Folhas": Mf.trimesh(), "Plumas": Mp.trimesh()}


def main():
    for nome, fn in (("taboa_lenhosa", taboa), ("junco_lenhoso", junco)):
        partes = fn()
        tris = exportar(partes, os.path.join(SAIDA, nome + ".glb"))
        exportar(partes, os.path.join(SAIDA, nome + "_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
        print(f"OK -> modelos/saida/{nome}.glb {tris} triângulos")
        for p, m in partes.items():
            b = m.bounds
            c = (b[0] + b[1]) / 2
            print(f"  {p} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}), tris={len(m.faces)}")


if __name__ == "__main__":
    main()
