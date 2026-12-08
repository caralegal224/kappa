"""Gera o modelo 3D da Asa-de-Espada (Aeroptera vastis) em peças animáveis.

Referências: lâmina do Dossiê de Kappa (Episódio II, "Swordwing"): a maior borboleta de Kappa,
mais de 1 m de envergadura, asas longas e retas para planar. As asas anteriores são lâminas
estreitas como espadas, varridas um pouco para a frente; as posteriores, mais curtas, também em
lâmina, apontam para trás, e o conjunto forma um "X". Turquesa-ciano iridescente, com nervuras
azul-escuras em arco, borda de ataque e pontas violeta e um contorno lilás. Tórax fino, abdômen
longo e segmentado (escuro, com anéis verde-oliva), antenas longas terminadas em clava.

Unidades em metros, frente para +Z, Y para cima. Cerca de 1,36 m de envergadura.
Peças: Corpo (cabeça, tórax, patas e antenas), Abdomen, AsaAE, AsaAD (anteriores), AsaPE, AsaPD.
Rode:  python modelos/gerar_asa.py  ->  modelos/saida/asa.glb (web) e asa_roblox.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, hexrgb, mistura, pintar, smin,
                      sphere, union)

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

AB = np.array([0.0, 0.0, -0.032])    # pivô do abdômen
# asas: base, ponta, largura máxima, posição da largura máxima, raio da borda de ataque
ASAS = {
    "AsaAE": (-1, np.array([0.024, 0.012, 0.022]), np.array([0.68, 0.034, 0.215]), 0.098, 0.28),
    "AsaAD": (1, np.array([0.024, 0.012, 0.022]), np.array([0.68, 0.034, 0.215]), 0.098, 0.28),
    "AsaPE": (-1, np.array([0.02, 0.006, -0.012]), np.array([0.42, 0.0, -0.335]), 0.075, 0.32),
    "AsaPD": (1, np.array([0.02, 0.006, -0.012]), np.array([0.42, 0.0, -0.335]), 0.075, 0.32),
}

rA = Ruido(seed=61, scale=60.0)
rB = Ruido(seed=62, scale=150.0)
rC = Ruido(seed=63, scale=400.0)

CIANO = hexrgb("#2cc6de")
CIANO_CLARO = hexrgb("#7eeaf2")
TEAL = hexrgb("#178ead")
NERVURA = hexrgb("#1d2a78")
VIOLETA = hexrgb("#8a4ad8")
LILAS = hexrgb("#c4a6f4")
CORPO = hexrgb("#3d3258")
CORPO_CLARO = hexrgb("#6d6590")
OLIVA = hexrgb("#748f58")
OLHO = hexrgb("#0e0c16")


def pontos(sx, B, T):
    B = B * np.array([sx, 1, 1])
    T = T * np.array([sx, 1, 1])
    a = T - B
    L = np.linalg.norm(a[[0, 2]])
    ax, az = a[0] / L, a[2] / L
    p = sx * np.array([az, 0.0, -ax])          # lado do bordo de fuga (para trás)
    return B, T, L, np.array([ax, 0.0, az]), p


def coords(P, sx, B, T):
    B, T, L, a, p = pontos(sx, B, T)
    q = P - B
    u = (q[..., 0] * a[0] + q[..., 2] * a[2]) / L
    v = q[..., 0] * p[0] + q[..., 2] * p[2]
    yb = B[1] + (T[1] - B[1]) * np.clip(u, 0, 1)
    return u, v, P[..., 1] - yb, L


def larguras(u, W, um):
    """Bordo de fuga convexo que afina até a ponta (a 'espada'); bordo de ataque quase reto."""
    uc = np.clip(u, 0, 1)
    sub = np.clip(uc / um, 0, 1)
    desce = np.clip((uc - um) / (1 - um), 0, 1)
    w = W * np.where(uc < um, 0.55 + 0.45 * np.sin(sub * np.pi / 2), (1 - desce ** 1.35) ** 0.9)
    lead = 0.012 * (1 - uc) + 0.002
    return w, lead


def sdf_asa(sx, B, T, W, um):
    def f(P):
        u, v, y, L = coords(P, sx, B, T)
        w, lead = larguras(u, W, um)
        d2 = np.maximum.reduce([-v - lead, v - w, -u * L, (u - 1) * L])
        esp = 0.0028 + 0.0016 * (1 - np.clip(u, 0, 1))            # mais grossa perto do corpo
        camber = 0.006 * np.sin(np.clip(v / np.maximum(w, 1e-3), 0, 1) * np.pi)
        d = np.maximum(d2, np.abs(y - camber) - esp)
        # nervura da borda de ataque, em relevo
        d = np.minimum(d, np.maximum(np.maximum(-u * L, (u - 0.97) * L), np.sqrt((v + lead * 0.5) ** 2 + (y - 0.001) ** 2) - 0.0045))
        return d + 0.0004 * rC(P)
    return f


def cor_asa(sx, B, T, W, um):
    def f(vv, n):
        u, v, y, L = coords(vv, sx, B, T)
        w, lead = larguras(u, W, um)
        rel = np.clip(v / np.maximum(w, 1e-3), -1, 1.2)
        c = mistura(CIANO, CIANO_CLARO, np.clip(0.2 + 0.7 * rA(vv), 0, 1))
        c = np.where((rB(vv) > 0.3)[:, None], mistura(c, TEAL, 0.55), c)             # manchas iridescentes
        c = mistura(c, TEAL, np.clip(1 - u * 5, 0, 0.6))                              # base mais escura
        # nervuras em arco, que nascem na borda de ataque e varrem até o bordo de fuga
        Bm, Tm, Lm, a, p = pontos(sx, B, T)
        cen = Bm - p * 0.22 + a * 0.05
        r = np.linalg.norm((vv - cen)[:, [0, 2]], axis=1)
        arco = (np.abs(np.sin(r * 30)) < 0.17) & (rel > 0.05) & (u > 0.06) & (u < 0.9)
        longa = np.abs(rel - 0.42) < 0.06                                             # nervura longitudinal
        c = np.where((arco | (longa & (u < 0.8)))[:, None], mistura(c, NERVURA, 0.85), c)
        # contorno lilás no bordo de fuga, borda de ataque e ponta violeta
        c = np.where((w - v < 0.007)[:, None], mistura(c, LILAS, 0.75), c)
        c = np.where((v + lead < 0.011)[:, None], VIOLETA, c)
        c = mistura(c, VIOLETA, np.clip((u - 0.8) * 5, 0, 0.9))
        return c
    return f


# ============================================================================= corpo
OLHOS = [np.array([sx * 0.013, 0.006, 0.062]) for sx in (-1, 1)]


def sdf_corpo(P):
    d = ellipsoid(P, (0, 0.002, 0.004), (0.02, 0.021, 0.04))                      # tórax
    d = smin(d, sphere(P, (0, 0.003, 0.055), 0.016), 0.008)                        # cabeça
    for o in OLHOS:
        d = smin(d, sphere(P, o, 0.011), 0.003)                                    # olhos compostos
    d = smin(d, capsule(P, (0, -0.006, 0.066), (0, -0.02, 0.07), 0.003, 0.0015), 0.002)   # probóscide enrolada
    for sx in (-1, 1):                                                             # antenas com clava
        a = np.array([sx * 0.006, 0.014, 0.064])
        m = np.array([sx * 0.03, 0.05, 0.13])
        e = np.array([sx * 0.052, 0.072, 0.2])
        d = smin(d, capsule(P, a, m, 0.0018, 0.0014), 0.002)
        d = smin(d, capsule(P, m, e, 0.0014, 0.0013), 0.001)
        d = smin(d, ellipsoid(P, e + np.array([sx * 0.002, 0.002, 0.006]), (0.004, 0.004, 0.01)), 0.002)
    for k, z in enumerate((0.024, 0.006, -0.012)):                                 # três pares de patas, dobradas
        for sx in (-1, 1):
            j = np.array([sx * 0.03, -0.022, z + 0.006])
            d = smin(d, capsule(P, (sx * 0.012, -0.012, z), j, 0.0026, 0.002), 0.002)
            d = smin(d, capsule(P, j, j + np.array([sx * 0.006, -0.016, -0.012 + 0.006 * k]), 0.002, 0.0012), 0.0015)
    d += 0.0006 * rC(P)
    return d


def cor_corpo(v, n):
    c = mistura(CORPO, CORPO_CLARO, 0.25 + 0.5 * rA(v * 3))
    c = np.where((v[:, 1] > 0.012)[:, None] & (np.abs(v[:, 0]) < 0.012)[:, None] & (v[:, 2] < 0.04)[:, None], mistura(c, OLIVA, 0.4), c)
    for o in OLHOS:
        c = np.where((np.linalg.norm(v - o, axis=1) < 0.0118)[:, None], OLHO, c)
    return c


def sdf_abdomen(P):
    z = P[..., 2]
    d = capsule(P, AB + (0, 0, 0.012), (0, -0.004, -0.37), 0.016, 0.007)
    seg = np.abs(np.sin((z - AB[2]) * 75))
    d -= 0.0016 * seg                                                              # segmentos
    return d + 0.0004 * rC(P)


def cor_abdomen(v, n):
    z = v[:, 2]
    c = mistura(CORPO, CORPO_CLARO, 0.2 + 0.4 * rA(v * 3))
    faixa = np.abs(np.sin((z - AB[2]) * 37.5)) < 0.45                             # anéis verde-oliva alternados
    c = np.where((faixa & (n[:, 1] > -0.3))[:, None], mistura(c, OLIVA, 0.75), c)
    losango = (np.abs(v[:, 0]) < 0.004) & (n[:, 1] > 0.6)                         # risca clara no dorso
    return np.where(losango[:, None], mistura(c, CORPO_CLARO, 0.6), c)


def main():
    partes = {}
    print("corpo…")
    partes["Corpo"] = pintar(esculpir(sdf_corpo, (-0.08, -0.06, -0.06), (0.08, 0.09, 0.23), 0.0011, 7000), cor_corpo)
    partes["Abdomen"] = pintar(esculpir(sdf_abdomen, (-0.03, -0.03, -0.4), (0.03, 0.03, -0.01), 0.0012, 3000), cor_abdomen)
    for nome, (sx, B, T, W, um) in ASAS.items():
        print(nome, "…")
        Bm, Tm, _, _, _ = pontos(sx, B, T)
        lo = np.minimum(Bm, Tm) - np.array([0.03, 0.02, 0.13])
        hi = np.maximum(Bm, Tm) + np.array([0.03, 0.02, 0.13])
        partes[nome] = pintar(esculpir(sdf_asa(sx, B, T, W, um), lo, hi, 0.0016, 5000), cor_asa(sx, B, T, W, um))
    tris = exportar(partes, os.path.join(SAIDA, "asa.glb"))
    exportar(partes, os.path.join(SAIDA, "asa_roblox.glb"), roblox=True)
    print("OK -> modelos/saida/asa.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}),")


if __name__ == "__main__":
    main()
