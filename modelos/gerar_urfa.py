"""Gera o modelo 3D do Urfa em peças animáveis, em duas pelagens (cinza-azulado e bege).

Referências: lâminas do Dossiê de Kappa (Episódio VII, "Grupo familiar de Urfas" e "Urfas
lutando"). Herbívoro da linhagem dos andarilhos: pernas em coluna, erguidas como as de um
elefante (as dianteiras cobertas de escamas grossas, com unhas largas); carapaça alta, com escudos
irregulares e manchas claras; pescoço médio e cabeça larga e rombuda, com bico; cauda grossa e
longa. Ao amadurecer, aglomerados de espinhos crescem em cada ombro: são as armas que os jovens
adultos batem umas contra as outras, "como troncos colidindo num rio". Os pulmões ficam no topo
da carapaça, por isso flutuam bem.

Unidades em metros, frente para +Z, Y para cima, pés no chão (y = 0). Cerca de 4,6 m do focinho
à ponta da cauda e 2,4 m de altura no topo da carapaça (adulto).
Peças (por pelagem, sufixo _cinza ou _bege): Corpo, EspinhosE, EspinhosD, Pescoco, Cabeca,
Mandibula, Cauda1, Cauda2, CoxaFE/CanelaFE ... CoxaTD/CanelaTD.
Rode:  python modelos/gerar_urfa.py  ->  modelos/saida/urfa.glb (web) e urfa_roblox.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar,
                      smax, smin, sphere, union)

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

N0 = np.array([0.0, 1.62, 1.3])      # pivô do pescoço
HD = np.array([0.0, 1.98, 2.02])     # pivô da cabeça
J = HD + np.array([0.0, -0.14, 0.12])  # pivô da mandíbula
T0 = np.array([0.0, 1.32, -1.42])    # pivô da cauda
T1 = np.array([0.0, 0.98, -2.12])    # meio da cauda
TP = np.array([0.0, 0.55, -2.85])    # ponta
PATAS = {  # ombro/quadril, joelho, pé
    "FE": (np.array([-0.78, 1.3, 0.92]), np.array([-0.86, 0.66, 1.02]), np.array([-0.86, 0.0, 0.98])),
    "FD": (np.array([0.78, 1.3, 0.92]), np.array([0.86, 0.66, 1.02]), np.array([0.86, 0.0, 0.98])),
    "TE": (np.array([-0.78, 1.28, -0.9]), np.array([-0.86, 0.64, -1.06]), np.array([-0.86, 0.0, -0.98])),
    "TD": (np.array([0.78, 1.28, -0.9]), np.array([0.86, 0.64, -1.06]), np.array([0.86, 0.0, -0.98])),
}
OMBRO = {"EspinhosE": -1, "EspinhosD": 1}

rA = Ruido(seed=51, scale=6.0)
rB = Ruido(seed=52, scale=2.5)
rC = Ruido(seed=53, scale=22.0)

PELAGENS = {
    "cinza": dict(casco="#5d6573", casco2="#727b88", sulco="#3b414c", mancha="#bdb6a7",
                  pele="#626468", pele2="#7b7c80", ventre="#a29d92"),
    "bege":  dict(casco="#a7977f", casco2="#bdae95", sulco="#6c604f", mancha="#e0d8c6",
                  pele="#8f8574", pele2="#a89d8a", ventre="#cfc5b0"),
}
OLHO = hexrgb("#16130f")
IRIS = hexrgb("#a8762e")
BICO = hexrgb("#3a3631")
UNHA = hexrgb("#d6ccb6")
ESPINHO = hexrgb("#d8cfbc")
ESPINHO_BASE = hexrgb("#6c6a66")


# ============================================================================= escudos (Voronoi sobre a cúpula)
_rng = np.random.default_rng(7)
SEMENTES = []
for z in (-1.05, -0.5, 0.05, 0.6, 1.1):                    # fileira vertebral
    SEMENTES.append((0.0, z + _rng.uniform(-0.08, 0.08)))
for sx in (-1, 1):
    for z in (-0.85, -0.2, 0.45, 1.0):                     # fileiras costais
        SEMENTES.append((sx * 0.58 + _rng.uniform(-0.07, 0.07), z + _rng.uniform(-0.1, 0.1)))
    for z in np.linspace(-1.3, 1.25, 9):                   # escudos marginais
        SEMENTES.append((sx * 1.0, z))
SEMENTES = np.array(SEMENTES)


def borda_escudo(x, z):
    """Distância (no plano) até a fronteira entre os dois escudos mais próximos."""
    pts = np.stack([x, z], axis=-1)[..., None, :]
    d = np.linalg.norm(pts - SEMENTES, axis=-1)
    d.sort(axis=-1)
    return d[..., 1] - d[..., 0]


# ============================================================================= corpo e carapaça
def topo(x, z):
    yy = 1 - (x / 1.08) ** 2 - ((z + 0.08) / 1.52) ** 2
    return 1.55 + 0.85 * np.sqrt(np.clip(yy, 0, 1))


def sdf_corpo(P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    d = ellipsoid(P, (0, 1.55, -0.08), (1.08, 0.85, 1.52))                # carapaça alta
    d = smax(d, -(y - 1.12), 0.12)                                         # base da carapaça
    d = smin(d, ellipsoid(P, (0, 1.12, -0.05), (1.12, 0.12, 1.56)), 0.1)  # aba da borda
    d = smin(d, ellipsoid(P, (0, 1.08, 0.0), (0.88, 0.42, 1.3)), 0.2)     # ventre/plastrão
    be = borda_escudo(x + 0.05 * rB(P), z + 0.05 * rB(P * 1.3))
    d += 0.02 * np.clip(1 - be / 0.06, 0, 1) * (y > 1.3)                   # sulcos entre os escudos
    d = smin(d, capsule(P, N0 + (0, -0.1, -0.35), N0 + (0, 0, 0.05), 0.42, 0.36), 0.15)   # base do pescoço
    d = smin(d, capsule(P, T0 + (0, 0.02, 0.3), T0, 0.36, 0.3), 0.15)                     # base da cauda
    for (S0, K, F) in PATAS.values():
        d = smin(d, sphere(P, S0, 0.36), 0.18)
    return d + 0.012 * rA(P) + 0.004 * rC(P)


def cor_corpo(pel):
    casco, casco2, sulco_c, mancha = (hexrgb(pel[k]) for k in ("casco", "casco2", "sulco", "mancha"))
    pele, pele2, ventre = hexrgb(pel["pele"]), hexrgb(pel["pele2"]), hexrgb(pel["ventre"])
    def f(v, n):
        x, y, z = v[:, 0], v[:, 1], v[:, 2]
        c = mistura(casco, casco2, 0.2 + 0.6 * rB(v * 1.4))
        be = borda_escudo(x + 0.05 * rB(v), z + 0.05 * rB(v * 1.3))
        c = mistura(c, sulco_c, np.clip(1 - be / 0.08, 0, 1) * 0.75)                       # contorno dos escudos
        c = mistura(c, casco2, np.clip(be / 0.4, 0, 1) * 0.35)                             # centro dos escudos mais claro
        c = np.where((rA(v * 1.3) > 0.12)[:, None], mistura(c, mancha, 0.72), c)            # manchas claras
        cp = mistura(pele, pele2, 0.3 + 0.5 * rB(v * 2))
        cp = np.where((n[:, 1] < -0.4)[:, None], mistura(cp, ventre, 0.6), cp)
        pele_m = (y < 1.18) | (z > 1.3) | (z < -1.45)
        return np.where(pele_m[:, None], cp, c)
    return f


# ============================================================================= espinhos dos ombros
def espinhos(sx):
    base = np.array([sx * 0.86, 1.78, 0.98])
    out = []
    for k, (dx, dy, dz, L) in enumerate([(0.55, 0.55, 0.25, 0.62), (0.75, 0.2, 0.35, 0.55), (0.35, 0.75, -0.05, 0.5),
                                        (0.7, 0.45, -0.25, 0.46), (0.4, 0.3, 0.6, 0.42), (0.85, -0.05, 0.05, 0.4),
                                        (0.55, 0.6, -0.5, 0.36)]):
        d = np.array([sx * dx, dy, dz])
        d /= np.linalg.norm(d)
        a = base + np.array([sx * 0.04 * k, 0.03 * (k % 3), -0.05 * (k % 2)])
        out.append((a, a + d * L))
    return base, out


def sdf_espinhos(sx):
    base, ls = espinhos(sx)
    def f(P):
        d = ellipsoid(P, base, (0.22, 0.16, 0.28))                            # calo ósseo do ombro
        for a, b in ls:
            d = smin(d, capsule(P, a, b, 0.11, 0.014), 0.06)
        return d + 0.006 * rC(P)
    return f


def cor_espinhos(sx):
    base, ls = espinhos(sx)
    def f(v, n):
        dist = np.linalg.norm(v - base, axis=1)
        return mistura(ESPINHO_BASE, ESPINHO, np.clip((dist - 0.18) * 4, 0, 1))
    return f


# ============================================================================= pescoço, cabeça e mandíbula
def sdf_pescoco(P):
    d = capsule(P, N0 + (0, -0.03, -0.1), HD + (0, -0.02, -0.04), 0.36, 0.27)
    h = np.clip(((P - N0) @ (HD - N0)) / ((HD - N0) @ (HD - N0)), 0, 1)
    d += 0.01 * np.abs(np.sin(h * 22))                                         # dobras da pele
    return d + 0.008 * rA(P * 2) + 0.003 * rC(P)


def cor_pele(pel):
    pele, pele2, ventre = hexrgb(pel["pele"]), hexrgb(pel["pele2"]), hexrgb(pel["ventre"])
    def f(v, n):
        c = mistura(pele, pele2, 0.3 + 0.5 * rB(v * 2))
        c = np.where((rC(v * 1.5) > 0.35)[:, None], mistura(c, ventre, 0.35), c)        # escamas claras
        return np.where((n[:, 1] < -0.4)[:, None], mistura(c, ventre, 0.6), c)
    return f


OLHOS = [HD + np.array([sx * 0.29, 0.1, 0.3]) for sx in (-1, 1)]   # na superfície da cabeça larga


def sdf_cabeca(P):
    d = union([
        flat(lambda q: capsule(q, HD + (0, 0.02, -0.06), HD + (0, -0.02, 0.45), 0.34, 0.26), P, HD, (1.15, 0.9, 1)),   # crânio largo
        ellipsoid(P, HD + (0, 0.08, 0.1), (0.36, 0.26, 0.32)),                        # testa
    ], 0.1)
    d = smin(d, flat(lambda q: capsule(q, HD + (0, -0.03, 0.42), HD + (0, -0.1, 0.66), 0.22, 0.12), P, HD + (0, 0, 0.5), (1.2, 0.9, 1)), 0.08)   # bico rombudo
    for o in OLHOS:
        d = smax(d, -sphere(P, o, 0.068), 0.015)                                      # órbita
        d = smin(d, sphere(P, o, 0.056), 0.005)                                       # globo ocular saliente
        d = smin(d, capsule(P, o + (0, 0.06, -0.05), o + (0, 0.065, 0.06), 0.035, 0.028), 0.02)   # pálpebra
    for sx in (-1, 1):
        d = smax(d, -sphere(P, HD + (sx * 0.06, 0.0, 0.72), 0.025), 0.006)               # narinas
    d = smax(d, -flat(lambda q: capsule(q, J + (0, -0.02, -0.06), J + (0, -0.06, 0.56), 0.18, 0.09), P, J, (1.15, 0.5, 1)), 0.03)
    return d + 0.006 * rA(P * 2) + 0.003 * rC(P)


def cor_cabeca(pel):
    base = cor_pele(pel)
    def f(v, n):
        c = base(v, n)
        loc = v - HD
        c = np.where((loc[:, 2] > 0.46)[:, None], mistura(c, BICO, np.clip((loc[:, 2] - 0.46) * 6, 0, 0.9)), c)
        for o in OLHOS:
            dist = np.linalg.norm(v - o, axis=1)
            fora = (v - o) @ np.array([np.sign(o[0]) * 0.8, 0.1, 0.6])               # lado que olha para fora
            c = np.where((dist < 0.062)[:, None], IRIS, c)
            c = np.where(((dist < 0.062) & (fora > 0.025))[:, None], OLHO, c)          # pupila
            c = np.where(((dist < 0.062) & (np.linalg.norm(v - o - np.array([np.sign(o[0]) * 0.03, 0.035, 0.03]), axis=1) < 0.014))[:, None], hexrgb("#e8e4da"), c)   # brilho
        return c
    return f


def sdf_mandibula(P):
    d = flat(lambda q: capsule(q, J + (0, -0.04, -0.06), J + (0, -0.1, 0.52), 0.2, 0.09), P, J + (0, -0.06, 0.2), (1.1, 0.5, 1))
    return d + 0.004 * rA(P * 2)


def cor_mandibula(pel):
    pele2, ventre = hexrgb(pel["pele2"]), hexrgb(pel["ventre"])
    def f(v, n):
        loc = v - J
        c = mistura(pele2, ventre, 0.5)
        return np.where((loc[:, 2] > 0.36)[:, None], BICO, c)
    return f


# ============================================================================= cauda (dois segmentos)
def sdf_cauda(a, b, ra, rb, ponta=False):
    def f(P):
        d = capsule(P, a, b, ra, rb)
        h = np.clip(((P - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
        d += 0.01 * np.abs(np.sin(h * 16))                                          # anéis
        if ponta:                                                                   # escudinhos no alto
            for k in range(4):
                c = a + (b - a) * (0.15 + 0.22 * k) + np.array([0, rb + (ra - rb) * (0.8 - 0.2 * k), 0])
                d = smin(d, ellipsoid(P, c, (0.05, 0.05, 0.08)), 0.03)
        return d + 0.008 * rA(P * 2)
    return f


# ============================================================================= pernas em coluna
def sdf_coxa(S0, K):
    def f(P):
        d = capsule(P, S0, K, 0.34, 0.27)
        d = smin(d, ellipsoid(P, S0 + (K - S0) * 0.35, (0.36, 0.4, 0.36)), 0.12)
        return d + 0.01 * rA(P * 2) + 0.006 * rC(P)
    return f


def unhas(F):
    out = []
    for k in range(4):
        a = (k - 1.5) * 0.42
        out.append(F + np.array([np.sin(a) * 0.29, 0.06, np.cos(a) * 0.29 + 0.03]))
    return out


def sdf_canela(K, F, dianteira):
    def f(P):
        d = capsule(P, K, F + (0, 0.14, 0), 0.27, 0.3)
        d = smin(d, ellipsoid(P, F + (0, 0.09, 0.03), (0.33, 0.12, 0.35)), 0.1)
        for u in unhas(F):
            d = smin(d, ellipsoid(P, u, (0.07, 0.06, 0.07)), 0.025)
        if dianteira:                                                  # escamas grossas
            d -= 0.018 * (np.abs(np.sin(P[..., 1] * 30 + rB(P) * 3) * np.sin(np.arctan2(P[..., 0] - K[0], P[..., 2] - K[2]) * 6)) > 0.6)
        return d + 0.008 * rA(P * 2)
    return f


def cor_perna(pel, F=None):
    base = cor_pele(pel)
    def f(v, n):
        c = base(v, n)
        if F is not None:
            for u in unhas(F):
                c = np.where((np.linalg.norm(v - u, axis=1) < 0.085)[:, None], UNHA, c)
        return c
    return f


def main():
    print("esculpindo…")
    geo = {"Corpo": esculpir(sdf_corpo, (-1.4, 0.4, -1.95), (1.4, 2.55, 1.85), 0.018, 16000)}
    for nome, sx in OMBRO.items():
        base, _ = espinhos(sx)
        geo[nome] = esculpir(sdf_espinhos(sx), base - 0.8, base + 0.8, 0.009, 2600)
    geo["Pescoco"] = esculpir(sdf_pescoco, N0 - 0.5, HD + 0.45, 0.012, 3000)
    geo["Cabeca"] = esculpir(sdf_cabeca, HD + (-0.5, -0.45, -0.45), HD + (0.5, 0.45, 0.9), 0.009, 6000)
    geo["Mandibula"] = esculpir(sdf_mandibula, J + (-0.3, -0.35, -0.25), J + (0.3, 0.15, 0.75), 0.008, 1800)
    geo["Cauda1"] = esculpir(sdf_cauda(T0 + (0, 0.02, 0.1), T1, 0.3, 0.2), np.minimum(T0, T1) - 0.45, np.maximum(T0, T1) + 0.45, 0.012, 2000)
    geo["Cauda2"] = esculpir(sdf_cauda(T1 + (0, 0.03, 0.06), TP, 0.2, 0.05, True), np.minimum(T1, TP) - 0.35, np.maximum(T1, TP) + 0.35, 0.01, 2000)
    for lado, (S0, K, F) in PATAS.items():
        geo["Coxa" + lado] = esculpir(sdf_coxa(S0, K), np.minimum(S0, K) - 0.5, np.maximum(S0, K) + 0.5, 0.012, 1800)
        geo["Canela" + lado] = esculpir(sdf_canela(K, F, lado[0] == "F"), np.minimum(K, F) - 0.5, np.maximum(K, F) + 0.45, 0.01, 3000)

    partes = {}
    for pn, pel in PELAGENS.items():
        cores = {"Corpo": cor_corpo(pel), "Pescoco": cor_pele(pel), "Cabeca": cor_cabeca(pel),
                 "Mandibula": cor_mandibula(pel), "Cauda1": cor_pele(pel), "Cauda2": cor_pele(pel)}
        for nome, sx in OMBRO.items():
            cores[nome] = cor_espinhos(sx)
        for lado, (S0, K, F) in PATAS.items():
            cores["Coxa" + lado] = cor_perna(pel)
            cores["Canela" + lado] = cor_perna(pel, F)
        for nome, m in geo.items():
            partes[f"{nome}_{pn}"] = pintar(m.copy(), cores[nome])
    tris = exportar(partes, os.path.join(SAIDA, "urfa.glb"))
    exportar(partes, os.path.join(SAIDA, "urfa_roblox.glb"), roblox=True)
    print("OK -> modelos/saida/urfa.glb", tris, "triângulos (", tris // 2, "por pelagem )")
    if "--previa" in sys.argv:
        prev = {}
        for nome, m in partes.items():
            q = m.copy()
            q.apply_translation([-1.6 if nome.endswith("_cinza") else 1.6, 0, 0])
            _ = q.vertex_normals
            prev[nome] = q
        exportar(prev, os.path.join(SAIDA, "urfa-previa.glb"))
    for nome, m in geo.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}),")


if __name__ == "__main__":
    main()
