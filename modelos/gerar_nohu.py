"""Gera o modelo 3D do Nohu (Nohochklao caseyii): o macho gigante e a fêmea pequena.

Referências: Dossiê de Kappa (Episódio III): "Herbívoro gigante que flutua quase totalmente
submerso, com os pulmões no topo da carapaça para se manter à tona. Pasta sem parar as plantas
aquáticas. Dimorfismo sexual extremo." O macho, do tamanho de um barco, "carrega um ecossistema
inteiro": no topo da carapaça cresce um jardim de capim e orquídeas Carapaxantha (azuis, violeta,
rosa, amarelas e brancas); da borda pende uma cortina de plantas onde se abrigam os Thrells; pescoço
grosso e longo, nadadeiras enormes de borda serrilhada. A fêmea tem até 2 m, é ágil, predadora de
presas pequenas, com "pescoço longo de cobra"; turquesa com pintas claras, bico em gancho e olho
amarelo.

Corpos esculpidos por campos de distância; jardim e cortina feitos por geometria procedural.
Unidades em metros, frente para +Z, Y para cima; no macho, y = 0 é a linha d'água (o jardim fica
logo acima dela). Peças do macho: Casco, Jardim, Cortina, Pescoco, Cabeca, Mandibula, NadFE, NadFD,
NadTE, NadTD. Peças da fêmea (prefixo F): FCasco, FPescoco1, FPescoco2, FCabeca, FNadFE, FNadFD,
FNadTE, FNadTD.
Rode:  python modelos/gerar_nohu.py  ->  modelos/saida/nohu.glb (web) e nohu_roblox.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar,
                      smax, smin, sphere, union)
from gerar_soberana import Malha, bezier, estrela, superficie, tubo

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)
rng = np.random.default_rng(77)
rA = Ruido(seed=81, scale=1.6)
rB = Ruido(seed=82, scale=0.7)
rC = Ruido(seed=83, scale=7.0)

# ---- macho
N0 = np.array([0.0, -0.62, 3.05])     # pivô do pescoço
HD = np.array([0.0, -1.0, 6.4])       # pivô da cabeça
JM = HD + np.array([0.0, -0.28, 0.25])  # pivô da mandíbula
NAD_M = {"NadFE": (-1, np.array([-2.1, -0.78, 1.9]), np.array([-3.95, -2.9, 0.35]), 1.05),
         "NadFD": (1, np.array([2.1, -0.78, 1.9]), np.array([3.95, -2.9, 0.35]), 1.05),
         "NadTE": (-1, np.array([-1.85, -0.72, -2.3]), np.array([-2.95, -1.55, -3.85]), 0.62),
         "NadTD": (1, np.array([1.85, -0.72, -2.3]), np.array([2.95, -1.55, -3.85]), 0.62)}
# ---- fêmea (origem no centro do corpo)
FN0 = np.array([0.0, 0.03, 0.52])
FN1 = np.array([0.0, 0.06, 0.98])
FHD = np.array([0.0, 0.07, 1.44])
NAD_F = {"FNadFE": (-1, np.array([-0.38, -0.03, 0.32]), np.array([-1.02, -0.14, -0.12]), 0.2),
         "FNadFD": (1, np.array([0.38, -0.03, 0.32]), np.array([1.02, -0.14, -0.12]), 0.2),
         "FNadTE": (-1, np.array([-0.33, -0.03, -0.42]), np.array([-0.62, -0.08, -0.78]), 0.12),
         "FNadTD": (1, np.array([0.33, -0.03, -0.42]), np.array([0.62, -0.08, -0.78]), 0.12)}

PELE = hexrgb("#3e5747")
PELE_CLARA = hexrgb("#6f8a6c")
PELE_ESC = hexrgb("#26372d")
VENTRE = hexrgb("#8f9a7e")
MUSGO = hexrgb("#5d7d35")
CASCO = hexrgb("#355040")
CASCO_CLARO = hexrgb("#5f7a5a")
BICO = hexrgb("#2b2a25")
OLHO_M = hexrgb("#d6b84a")
F_TURQ = hexrgb("#2e8f7c")
F_TURQ_ESC = hexrgb("#1c5d58")
F_PINTA = hexrgb("#b9e6cc")
F_VENTRE = hexrgb("#a7cdb4")
F_OLHO = hexrgb("#f1d23a")


def lamina(P, a, b, n, larg, esp, serra=0.0, sx=1):
    """Nadadeira em forma de lâmina, no referencial dela (a = base, b = ponta, n = normal)."""
    e1 = (b - a) / np.linalg.norm(b - a)
    e3 = n - e1 * (n @ e1)
    e3 /= np.linalg.norm(e3)
    e2 = np.cross(e3, e1)
    q = P - a
    L = np.linalg.norm(b - a)
    u, v, w = q @ e1, q @ e2, q @ e3
    h = np.clip(u / L, 0, 1)
    wv = larg * (0.55 + 0.45 * np.sin(np.pi * np.clip(h * 0.9 + 0.1, 0, 1))) * (1 - h ** 3)
    borda = v * sx < 0                                                   # bordo de fuga, serrilhado
    wv = wv + borda * serra * larg * np.abs(np.sin(h * 26)) * (h > 0.25)
    d2 = np.maximum.reduce([np.abs(v) - wv, -u, u - L])
    return smax(d2, np.abs(w) - esp * (1 - 0.7 * h), 0.02)


# ============================================================================= macho: casco, pescoço, cabeça
def topo_casco(x, z):
    a = 1 - (x / 2.45) ** 2 - ((z + 0.1) / 3.1) ** 2
    return np.where(a > 0, np.minimum(0.12, -0.35 + 0.7 * np.sqrt(np.clip(a, 0, 1))), -1)


def sdf_casco(P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    d = ellipsoid(P, (0, -0.35, -0.1), (2.6, 0.7, 3.3))
    d = smax(d, y - 0.12, 0.25)                                              # topo achatado: o "chão" do jardim
    d = smin(d, ellipsoid(P, (0, -0.32, -3.0), (1.1, 0.3, 1.2)), 0.35)       # traseira pontuda
    d = smin(d, ellipsoid(P, (0, -0.28, -0.1), (2.75, 0.16, 3.45)), 0.12)    # borda fina
    d = smin(d, ellipsoid(P, (0, -0.8, 0.15), (2.0, 0.5, 2.8)), 0.3)         # plastrão
    d = smin(d, capsule(P, (0, -0.6, 2.3), N0 + (0, 0, 0.1), 0.92, 0.82), 0.35)   # base do pescoço
    for nome, (sx, S0, T, L) in NAD_M.items():
        d = smin(d, sphere(P, S0, 0.38 * L), 0.4)                             # ombros e quadris
    d += 0.035 * (np.abs(np.sin(x * 2.2 + 0.4 * rB(P))) * np.abs(np.sin(z * 1.8)) < 0.08) * (y > -0.3)   # placas
    return d + 0.03 * rA(P) + 0.01 * rC(P)


def cor_casco(v, n):
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    c = mistura(CASCO, CASCO_CLARO, 0.2 + 0.5 * rB(v))
    c = np.where((rA(v * 1.5) > 0.25)[:, None], mistura(c, MUSGO, 0.55), c)            # musgo e algas
    c = np.where((rC(v) > 0.45)[:, None], mistura(c, PELE_ESC, 0.5), c)
    c = np.where((n[:, 1] < -0.4)[:, None], mistura(c, VENTRE, 0.5), c)
    pele = (z > 2.6) | (y < -0.9)
    return np.where(pele[:, None], mistura(PELE, PELE_CLARA, 0.25 + 0.4 * rB(v * 2)), c)


def cor_pele(base=PELE, clara=PELE_CLARA, esc=PELE_ESC):
    def f(v, n):
        c = mistura(base, clara, 0.2 + 0.5 * rB(v * 2))
        placa = (np.abs(np.sin(v[:, 0] * 5 + rC(v) * 2)) * np.abs(np.sin(v[:, 2] * 4.5))) < 0.12   # escamas
        c = np.where(placa[:, None], mistura(c, esc, 0.3), c)
        c = np.where((rA(v * 2.5) > 0.35)[:, None], mistura(c, MUSGO, 0.35), c)
        return np.where((n[:, 1] < -0.45)[:, None], mistura(c, VENTRE, 0.6), c)
    return f


def sdf_pescoco(P):
    d = capsule(P, N0 + (0, 0, -0.15), HD + (0, 0.02, -0.05), 0.8, 0.52)
    h = np.clip(((P - N0) @ (HD - N0)) / ((HD - N0) @ (HD - N0)), 0, 1)
    d += 0.03 * np.abs(np.sin(h * 30))                                       # dobras grossas
    return d + 0.025 * rA(P * 2) + 0.01 * rC(P)


OLHOS_M = [HD + np.array([sx * 0.5, 0.16, 0.4]) for sx in (-1, 1)]   # saltados, na lateral da cabeça


def sdf_cabeca(P):
    d = flat(lambda q: capsule(q, HD + (0, 0.04, -0.12), HD + (0, -0.12, 0.95), 0.55, 0.3), P, HD, (1.1, 0.8, 1))
    d = smin(d, capsule(P, HD + (0, -0.12, 0.9), HD + (0, -0.32, 1.12), 0.2, 0.06), 0.1)   # bico em gancho
    for o in OLHOS_M:
        sx = np.sign(o[0])
        d = smin(d, sphere(P, o - (sx * 0.08, 0, 0), 0.14), 0.06)                              # órbita
        d = smin(d, sphere(P, o + (sx * 0.02, 0, 0), 0.12), 0.01)                              # o olho
        d = smin(d, capsule(P, o + (sx * 0.0, 0.13, -0.12), o + (sx * 0.0, 0.14, 0.12), 0.06, 0.04), 0.05)   # pálpebra
    d = smax(d, -flat(lambda q: capsule(q, JM + (0, 0, -0.2), JM + (0, -0.05, 0.85), 0.24, 0.1), P, JM, (1.1, 0.45, 1)), 0.04)
    return d + 0.02 * rA(P * 2) + 0.008 * rC(P)


def cor_cabeca(v, n):
    c = cor_pele()(v, n)
    loc = v - HD
    c = np.where((loc[:, 2] > 0.85)[:, None], mistura(c, BICO, np.clip((loc[:, 2] - 0.85) * 5, 0, 0.9)), c)
    for o in OLHOS_M:
        o = o + np.array([np.sign(o[0]) * 0.02, 0, 0])
        dist = np.linalg.norm(v - o, axis=1)
        c = np.where((dist < 0.21)[:, None], mistura(c, hexrgb("#1c2a22"), np.clip(1 - (dist - 0.15) / 0.06, 0, 0.8)), c)   # contorno escuro
        c = np.where((dist < 0.152)[:, None], OLHO_M, c)
        loc = v - o
        pupila = (np.abs(loc[:, 1]) < 0.03) & ((loc @ np.array([np.sign(o[0]), 0, 0])) > 0.09)
        c = np.where(((dist < 0.152) & pupila)[:, None], hexrgb("#141410"), c)
    return c


def sdf_mandibula(P):
    return flat(lambda q: capsule(q, JM + (0, -0.02, -0.2), JM + (0, -0.08, 0.8), 0.26, 0.1), P, JM, (1.05, 0.5, 1)) + 0.01 * rA(P * 2)


def sdf_nad(sx, S0, T, L, esc=1.0):
    def f(P):
        n = np.array([sx * 0.55, 1.0, 0.15])
        d = lamina(P, S0, T, n, 0.88 * L * esc, 0.13 * L * esc, serra=0.12, sx=sx)
        return d + 0.012 * rA(P * 3)
    return f


# ============================================================================= macho: jardim e cortina
def jardim():
    M = Malha()
    verdes = [hexrgb(h) for h in ("#9ac24a", "#7fb03c", "#b8d65a", "#6f9a3a", "#cde07a")]
    n = 0
    while n < 1100:                                                          # capim
        x, z = rng.uniform(-2.4, 2.4), rng.uniform(-3.2, 3.0)
        if (x / 2.3) ** 2 + ((z + 0.1) / 2.95) ** 2 > 1:
            continue
        n += 1
        y0 = float(topo_casco(np.array([x]), np.array([z]))[0]) - 0.02
        h = rng.uniform(0.22, 0.6)
        a = rng.uniform(0, 2 * np.pi)
        dobra = np.array([np.cos(a), 0, np.sin(a)]) * h * rng.uniform(0.2, 0.5)
        w = rng.uniform(0.03, 0.05)
        lado = np.array([-np.sin(a), 0, np.cos(a)]) * w
        base = np.array([x, y0, z])
        meio = base + np.array([0, h * 0.55, 0]) + dobra * 0.3
        ponta = base + np.array([0, h, 0]) + dobra
        cor = verdes[rng.integers(len(verdes))]
        v = np.array([base - lado, base + lado, meio - lado * 0.6, meio + lado * 0.6, ponta])
        cs = [cor * 0.7, cor * 0.7, cor, cor, cor * 1.1]
        M.add(v, [[0, 1, 2], [1, 3, 2], [2, 3, 4]], cs)                       # frente
        M.add(v.copy(), [[0, 2, 1], [1, 2, 3], [2, 4, 3]], cs)                # verso (vértices próprios)
    # orquídeas Carapaxantha: hastes com buquês (azul, violeta, rosa, amarelo, branco)
    cores = [("#3546c8", "#7a8cf2"), ("#8a4ad0", "#c79af0"), ("#f08fa8", "#ffd0dc"), ("#f2d84a", "#fff2a8"), ("#f4f4f0", "#ffffff")]
    for k in range(34):
        while True:
            x, z = rng.uniform(-2.3, 2.3), rng.uniform(-3.0, 2.8)
            if (x / 2.2) ** 2 + ((z + 0.1) / 2.85) ** 2 < 1:
                break
        y0 = float(topo_casco(np.array([x]), np.array([z]))[0])
        cp, cc = (hexrgb(h) for h in cores[k % len(cores)])
        alta = k % 5 in (0, 1)                                                # azuis e violeta em espigas altas
        h = rng.uniform(0.7, 1.2) if alta else rng.uniform(0.25, 0.45)
        topo = np.array([x + rng.uniform(-0.1, 0.1), y0 + h, z + rng.uniform(-0.1, 0.1)])
        tubo(M, [np.array([x, y0, z]), (np.array([x, y0, z]) + topo) / 2 + np.array([0.05, 0, 0]), topo], [0.018, 0.014, 0.01],
             lambda tt, a, p: hexrgb("#4f7a2e"), lados=4, tampa=False)
        nf = 9 if alta else 5
        for i in range(nf):
            if alta:
                p = topo - np.array([0, i * 0.07, 0]) + np.array([np.cos(i * 2.4), 0, np.sin(i * 2.4)]) * 0.05
            else:
                p = topo + np.array([np.cos(i * 1.26), 0.02, np.sin(i * 1.26)]) * 0.07
            d = np.array([np.cos(i * 2.4) * 0.6, 0.6, np.sin(i * 2.4) * 0.6])
            estrela(M, p, d, rng.uniform(0.045, 0.07), mistura(cp, cc, rng.uniform(0, 0.4)), cc)
    return M.trimesh()


def cortina():
    """Cortina de plantas pendendo da borda do casco (abrigo dos Thrells)."""
    M = Malha()
    folhas_c = [hexrgb(h) for h in ("#2e5a2a", "#3f7034", "#24452a", "#7a4a2a", "#9a5a2e")]
    for k in range(72):
        a = rng.uniform(0, 2 * np.pi)
        r = rng.uniform(0.55, 0.95)
        x, z = np.cos(a) * 2.5 * r, np.sin(a) * 3.15 * r - 0.1
        if z > 2.4 and abs(x) < 1.2:
            continue                                                          # não na frente do pescoço
        topo = np.array([x, -0.45, z])
        L = rng.uniform(1.5, 5.5) * (1.1 - 0.4 * r)
        balanco = np.array([rng.uniform(-0.3, 0.3), 0, rng.uniform(-0.4, 0.1)])
        pts = bezier([topo, topo + np.array([0, -L * 0.4, 0]) + balanco * 0.5, topo + np.array([0, -L, 0]) + balanco], 14)
        tubo(M, pts, np.linspace(0.03, 0.012, 14), lambda tt, a_, p: mistura(hexrgb("#2a4a26"), hexrgb("#4a3a26"), tt), lados=4)
        for i in range(2, 14, 1):                                             # folhinhas alternadas
            p = pts[i]
            ang = i * 2.2 + k
            d = np.array([np.cos(ang), -0.35, np.sin(ang)])
            d /= np.linalg.norm(d)
            cor = folhas_c[rng.integers(len(folhas_c))]
            lado = np.cross(d, [0, 1, 0])
            lado /= np.linalg.norm(lado) + 1e-9
            comp = rng.uniform(0.2, 0.34)
            v = np.array([p, p + d * comp * 0.5 + lado * comp * 0.3, p + d * comp, p + d * comp * 0.5 - lado * comp * 0.3])
            cs = [cor * 0.8, cor, cor * 1.1, cor]
            M.add(v, [[0, 1, 2], [0, 2, 3]], cs)
            M.add(v.copy(), [[0, 2, 1], [0, 3, 2]], cs)
    return M.trimesh()


# ============================================================================= fêmea: pescoço de cobra
def sdf_fcasco(P):
    d = ellipsoid(P, (0, 0.0, -0.05), (0.5, 0.17, 0.64))
    d = smin(d, ellipsoid(P, (0, -0.03, -0.05), (0.54, 0.04, 0.68)), 0.03)
    d = smin(d, capsule(P, (0, 0.0, 0.4), FN0 + (0, 0, 0.05), 0.15, 0.13), 0.06)
    d = smin(d, capsule(P, (0, -0.02, -0.6), (0, -0.04, -0.85), 0.06, 0.015), 0.04)
    for nome, (sx, S0, T, L) in NAD_F.items():
        d = smin(d, sphere(P, S0, 0.09), 0.05)
    return d + 0.006 * rA(P * 6) + 0.002 * rC(P * 4)


def cor_femea(v, n):
    c = mistura(F_TURQ, F_TURQ_ESC, 0.25 + 0.5 * rB(v * 5))
    pinta = rC(v * 16) > 0.28
    c = np.where(pinta[:, None], mistura(c, F_PINTA, 0.75), c)               # pintas claras
    c = np.where((n[:, 1] < -0.4)[:, None], mistura(c, F_VENTRE, 0.6), c)
    return c


def sdf_fpesc(a, b, ra, rb):
    def f(P):
        d = capsule(P, a, b, ra, rb)
        h = np.clip(((P - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
        return d + 0.004 * np.abs(np.sin(h * 30)) + 0.003 * rA(P * 6)
    return f


F_OLHOS = [FHD + np.array([sx * 0.07, 0.04, 0.13]) for sx in (-1, 1)]


def sdf_fcabeca(P):
    d = flat(lambda q: capsule(q, FHD + (0, 0, -0.04), FHD + (0, -0.02, 0.24), 0.1, 0.06), P, FHD, (1.1, 0.85, 1))
    d = smin(d, capsule(P, FHD + (0, -0.02, 0.23), FHD + (0, -0.07, 0.3), 0.05, 0.012), 0.02)   # gancho
    for o in F_OLHOS:
        d = smin(d, sphere(P, o, 0.022), 0.006)
    d = smax(d, -flat(lambda q: capsule(q, FHD + (0, -0.05, 0.0), FHD + (0, -0.06, 0.26), 0.045, 0.02), P, FHD, (1, 0.4, 1)), 0.01)
    return d + 0.002 * rA(P * 8)


def cor_fcabeca(v, n):
    c = cor_femea(v, n)
    loc = v - FHD
    c = np.where((loc[:, 2] > 0.22)[:, None], mistura(c, BICO, 0.7), c)
    for o in F_OLHOS:
        dist = np.linalg.norm(v - o, axis=1)
        c = np.where((dist < 0.024)[:, None], F_OLHO, c)
        c = np.where((dist < 0.024)[:, None] & (((v - o) @ np.array([np.sign(o[0]), 0, 0.3])) > 0.012)[:, None], hexrgb("#101010"), c)
    return c


def sdf_fnad(sx, S0, T, larg):
    def f(P):
        return lamina(P, S0, T, np.array([sx * 0.3, 1.0, 0.1]), larg, 0.025, serra=0.1, sx=sx) + 0.002 * rA(P * 8)
    return f


def main():
    partes = {}
    print("macho: casco…")
    partes["Casco"] = pintar(esculpir(sdf_casco, (-3.2, -1.7, -4.6), (3.2, 0.5, 3.8), 0.045, 22000), cor_casco)
    print("pescoço, cabeça…")
    partes["Pescoco"] = pintar(esculpir(sdf_pescoco, N0 + (-1.0, -1.0, -0.6), HD + (1.0, 1.0, 0.4), 0.03, 6000), cor_pele())
    partes["Cabeca"] = pintar(esculpir(sdf_cabeca, HD + (-0.75, -0.7, -0.5), HD + (0.75, 0.6, 1.3), 0.018, 7000), cor_cabeca)
    partes["Mandibula"] = pintar(esculpir(sdf_mandibula, JM + (-0.4, -0.35, -0.4), JM + (0.4, 0.2, 1.0), 0.016, 2000), cor_pele())
    for nome, (sx, S0, T, L) in NAD_M.items():
        print(nome, "…")
        lo = np.minimum(S0, T) - 0.9
        hi = np.maximum(S0, T) + 0.9
        partes[nome] = pintar(esculpir(sdf_nad(sx, S0, T, L), lo, hi, 0.035, 3500), cor_pele())
    print("jardim e cortina…")
    partes["Jardim"] = jardim()
    partes["Cortina"] = cortina()
    print("fêmea…")
    partes["FCasco"] = pintar(esculpir(sdf_fcasco, (-0.7, -0.3, -0.95), (0.7, 0.3, 0.75), 0.008, 6000), cor_femea)
    partes["FPescoco1"] = pintar(esculpir(sdf_fpesc(FN0 + (0, 0, -0.05), FN1, 0.12, 0.1), FN0 - 0.25, FN1 + 0.25, 0.006, 2000), cor_femea)
    partes["FPescoco2"] = pintar(esculpir(sdf_fpesc(FN1 + (0, 0, -0.03), FHD, 0.1, 0.085), FN1 - 0.25, FHD + 0.25, 0.006, 2000), cor_femea)
    partes["FCabeca"] = pintar(esculpir(sdf_fcabeca, FHD + (-0.2, -0.2, -0.15), FHD + (0.2, 0.2, 0.4), 0.004, 3500), cor_fcabeca)
    for nome, (sx, S0, T, larg) in NAD_F.items():
        lo = np.minimum(S0, T) - 0.3
        hi = np.maximum(S0, T) + 0.3
        partes[nome] = pintar(esculpir(sdf_fnad(sx, S0, T, larg), lo, hi, 0.006, 1500), cor_femea)
    tris = exportar(partes, os.path.join(SAIDA, "nohu.glb"))
    exportar(partes, os.path.join(SAIDA, "nohu_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/nohu.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}),  tris={len(m.faces)}")


if __name__ == "__main__":
    main()
