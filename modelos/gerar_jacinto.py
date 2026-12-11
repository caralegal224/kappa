"""Gera o Jacinto-Palácio (Palatornia turrita) e a Mariposa-lança (Phalangopteris custodia).

Referências: Dossiê de Kappa (Episódio VII). O Jacinto-Palácio é "uma planta em forma de torre que
se ergue três metros acima do tapete", parente do aguapé: uma torre cônica de folhas duras e
pontudas, sobrepostas como escamas, coroada por uma espiga densa de flores magenta de seis pétalas.
Algumas escondem a guarnição: a Mariposa-lança, descendente da monarca, que vive em colônias sem
rainha e faz ninhos dentro da planta (celas amarelas de boca escura). A mariposa tem corpo
vermelho-alaranjado, pernas longas, pretas e articuladas, um escudo facial azul-escuro com dois
olhos negros, peças bucais em forma de seringa (a "lança") e um ovipositor farpado; asas com o
desenho da monarca, em magenta, laranja e azul.

Escala: no jacinto, y = 0 é a linha d'água (a torre e a espiga chegam a ~3,05 m; as raízes plumosas
descem ~1,2 m). A mariposa tem ~0,16 m de corpo e ~0,34 m de envergadura, com as asas abertas.
Peças do jacinto: Torre, Espiga, Flores, Ninhos, Boias, Raizes.
Peças da mariposa: Corpo (com as pernas), AsaE, AsaD.
Rode:  python modelos/gerar_jacinto.py  ->  modelos/saida/jacinto.glb, mariposa.glb (+ *_roblox.glb)
"""
import os
import sys

import numpy as np
import trimesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar,
                      smax, smin, sphere, union)
from gerar_soberana import Malha, bezier, superficie, tubo

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)
rng = np.random.default_rng(303)

VERDE_ESC = hexrgb("#2c5524")
VERDE = hexrgb("#4f8a34")
VERDE_CLARO = hexrgb("#8fcb5a")
PONTA = hexrgb("#c8d86a")
MAGENTA = hexrgb("#df3ccf")
MAGENTA_CLARO = hexrgb("#ff9df0")
GARGANTA = hexrgb("#fff0fa")
CELA = hexrgb("#c9b03e")
CELA_ESC = hexrgb("#2a1416")
RAIZ = hexrgb("#33263a")
RAIZ_CLARA = hexrgb("#6a4a6a")
BOIA = hexrgb("#7db44c")


def folha_torre(M, base, ang, h, L, W):
    """Folha dura e pontuda, em concha, que abraça a torre e sobe com a ponta para fora."""
    fora = np.array([np.cos(ang), 0.0, np.sin(ang)])
    lado = np.array([-np.sin(ang), 0.0, np.cos(ang)])
    up = np.array([0.0, 1.0, 0.0])
    U, Vn = 12, 7
    u = np.linspace(0, 1, U)[:, None]
    v = np.linspace(-1, 1, Vn)[None, :]
    w = W * (1 - u) ** 0.85 * (1 + 0.15 * np.sin(np.pi * u))           # larga na base, ponta aguda
    inclina = 0.22 + 0.5 * u ** 2                                        # a ponta se abre para fora
    P = (base + up * (u * L)[..., None] + fora * (u * L * inclina)[..., None]
         + lado * (v * w)[..., None] - fora * ((v ** 2) * w * 0.45)[..., None])   # concha
    t = u + 0 * v
    c = mistura(VERDE_ESC, VERDE, np.clip(0.3 + 0.6 * t + 0.15 * rng.uniform(-1, 1), 0, 1))
    c = np.where((np.abs(v) < 0.18)[..., None], mistura(c, VERDE_CLARO, 0.55), c)   # nervura clara
    c = np.where((np.abs(np.sin(v * 7)) < 0.15)[..., None], mistura(c, VERDE_CLARO, 0.2), c)   # estrias
    c = mistura(c, PONTA, np.clip((t - 0.8) * 4, 0, 0.7))
    superficie(M, P, c, esp=0.008)


def torre():
    M = Malha()
    n = 64
    for i in range(n):
        f = i / n
        h = 0.02 + f * 1.75
        ang = i * 2.39996
        r = 0.08 + 0.5 * (1 - f) ** 1.2
        base = np.array([np.cos(ang) * r, h, np.sin(ang) * r])
        folha_torre(M, base, ang, h, L=0.95 - 0.35 * f + rng.uniform(-0.08, 0.08), W=0.3 - 0.13 * f)
    return M.trimesh()


def flor6(M, centro, normal, r, cor):
    """Florzinha de jacinto: seis pétalas abertas e pontudas, a garganta clara no centro."""
    normal = normal / np.linalg.norm(normal)
    a1 = np.cross(normal, [0, 1, 0]) if abs(normal[1]) < 0.9 else np.cross(normal, [1, 0, 0])
    a1 /= np.linalg.norm(a1)
    a2 = np.cross(normal, a1)
    verts, faces, cores = [centro - normal * r * 0.15], [], [GARGANTA]
    for k in range(6):
        a = k / 6 * 2 * np.pi
        d = np.cos(a) * a1 + np.sin(a) * a2
        dl = np.cos(a + 0.42) * a1 + np.sin(a + 0.42) * a2
        dr = np.cos(a - 0.42) * a1 + np.sin(a - 0.42) * a2
        i0 = len(verts)
        verts += [centro + dl * r * 0.45 + normal * r * 0.12, centro + d * r + normal * r * 0.05, centro + dr * r * 0.45 + normal * r * 0.12]
        cores += [mistura(cor, GARGANTA, 0.3), mistura(cor, MAGENTA_CLARO, 0.5), mistura(cor, GARGANTA, 0.3)]
        faces += [[0, i0, i0 + 1], [0, i0 + 1, i0 + 2]]
    verts = np.array(verts)
    M.add(verts, faces, cores)
    M.add(verts - normal * 0.004, [[a, c, b] for a, b, c in faces], [mistura(np.array(c), MAGENTA, 0.4) for c in cores])


def espiga_pts():
    return bezier([[0, 1.3, 0], [0.04, 2.0, -0.02], [-0.05, 2.6, 0.03], [0.02, 3.05, 0]], 30)


def hastes_laterais():
    out = []
    for ang, h in ((0.6, 1.05), (2.9, 0.85), (4.6, 1.25), (1.8, 0.6), (5.5, 0.75)):
        fora = np.array([np.cos(ang), 0, np.sin(ang)])
        b = np.array([0, h, 0]) + fora * 0.25
        out.append(bezier([b, b + fora * 0.25 + np.array([0, 0.25, 0]), b + fora * 0.45 + np.array([0, 0.55, 0])], 10))
    return out


def espiga():
    M = Malha()
    cor = lambda tt, a, p: mistura(VERDE, VERDE_CLARO, tt)
    tubo(M, espiga_pts(), np.linspace(0.07, 0.022, 30), cor, lados=7)
    for pts in hastes_laterais():
        tubo(M, pts, np.linspace(0.03, 0.015, len(pts)), cor, lados=5)
    return M.trimesh()


def flores():
    M = Malha()
    eixo = espiga_pts()
    n = 110
    for i in range(n):                                   # espiga densa, em espiral
        f = i / n
        j = int(6 + f * 23)
        p = eixo[j]
        ang = i * 2.39996
        fora = np.array([np.cos(ang), 0, np.sin(ang)])
        haste = rng.uniform(0.12, 0.2) * (1.25 - 0.6 * f)
        d = fora * 0.85 + np.array([0, 0.45, 0])
        q = p + d / np.linalg.norm(d) * haste
        tubo(M, [p, q], [0.008, 0.006], lambda tt, a, pp: VERDE, lados=4, tampa=False)
        flor6(M, q, d, rng.uniform(0.11, 0.16) * (1.15 - 0.4 * f), mistura(MAGENTA, MAGENTA_CLARO, rng.uniform(0, 0.35)))
    for pts in hastes_laterais():                         # flores das hastes laterais
        for k in range(9):
            ang = k * 2.4
            p = pts[-1] + np.array([np.cos(ang) * 0.09, -k * 0.04, np.sin(ang) * 0.09])
            d = np.array([np.cos(ang), 0.6, np.sin(ang)])
            flor6(M, p, d, rng.uniform(0.1, 0.14), mistura(MAGENTA, MAGENTA_CLARO, rng.uniform(0, 0.35)))
    return M.trimesh()


def ninhos():
    """Bocas dos ninhos da Mariposa-lança espiando entre as folhas: celas amarelas de boca escura."""
    M = Malha()
    for k in range(11):
        h = rng.uniform(0.35, 1.45)
        f = (h - 0.02) / 1.75
        r = 0.08 + 0.5 * (1 - f) ** 1.2 + 0.06
        ang = rng.uniform(0, 2 * np.pi)
        fora = np.array([np.cos(ang), 0.25, np.sin(ang)])
        fora /= np.linalg.norm(fora)
        b = np.array([np.cos(ang) * r * 0.8, h, np.sin(ang) * r * 0.8])
        pts = [b, b + fora * 0.06, b + fora * 0.1]
        tubo(M, pts, [0.03, 0.045, 0.04], lambda tt, a, p: mistura(CELA, hexrgb("#8a7a2a"), 0.3 * (np.abs(np.sin(a * 3)) < 0.3)), lados=8, tampa=False)
        # boca escura
        c = b + fora * 0.1
        a1 = np.cross(fora, [0, 1, 0])
        a1 /= np.linalg.norm(a1)
        a2 = np.cross(fora, a1)
        verts = [c - fora * 0.01] + [c + (np.cos(t) * a1 + np.sin(t) * a2) * 0.036 for t in np.linspace(0, 2 * np.pi, 9)[:-1]]
        faces = [[0, i + 1, (i + 1) % 8 + 1] for i in range(8)]
        M.add(verts, faces, [CELA_ESC] * 9)
        M.add([v + fora * 0.001 for v in verts], [[a, c_, b_] for a, b_, c_ in faces], [CELA_ESC] * 9)
    return M.trimesh()


def boias():
    """Pecíolos inchados de flutuação na linha d'água (como os do aguapé)."""
    M = Malha()
    for k in range(7):
        ang = k / 7 * 2 * np.pi + rng.uniform(-0.2, 0.2)
        fora = np.array([np.cos(ang), 0, np.sin(ang)])
        a = fora * 0.25 + np.array([0, 0.02, 0])
        b = fora * 0.75 + np.array([0, 0.08, 0])
        pts = bezier([a, (a + b) / 2 + np.array([0, 0.06, 0]), b], 10)
        t = np.linspace(0, 1, 10)
        tubo(M, pts, 0.05 + 0.13 * np.sin(np.pi * t) ** 0.8, lambda tt, aa, p: mistura(BOIA, VERDE_CLARO, 0.3 * (np.abs(np.sin(aa * 2)) < 0.3)), lados=9)
    return M.trimesh()


def raizes():
    M = Malha()
    for k in range(30):
        ang = rng.uniform(0, 2 * np.pi)
        r0 = rng.uniform(0.05, 0.45)
        a = np.array([np.cos(ang) * r0, -0.02, np.sin(ang) * r0])
        L = rng.uniform(0.6, 1.25)
        pts = bezier([a, a + np.array([rng.uniform(-0.1, 0.1), -L * 0.5, rng.uniform(-0.1, 0.1)]), a + np.array([rng.uniform(-0.2, 0.2), -L, rng.uniform(-0.2, 0.2)])], 10)
        tubo(M, pts, np.linspace(0.018, 0.006, 10), lambda tt, aa, p: mistura(RAIZ, RAIZ_CLARA, tt * 0.6), lados=4)
        for i in range(2, 9, 2):                                       # pelinhos (raízes plumosas)
            p = pts[i]
            for s in (-1, 1):
                d = np.array([s * rng.uniform(0.3, 1), -0.6, rng.uniform(-1, 1)])
                d /= np.linalg.norm(d)
                tubo(M, [p, p + d * 0.08], [0.004, 0.002], lambda tt, aa, pp: RAIZ_CLARA, lados=3, tampa=False)
    return M.trimesh()


# ============================================================================= Mariposa-lança
LARANJA = hexrgb("#e5481e")
LARANJA_CLARO = hexrgb("#f39a3a")
ESCUDO = hexrgb("#383a6c")
PRETO = hexrgb("#141216")
ASA_MAG = hexrgb("#d0478f")
ASA_AZUL = hexrgb("#3d5fd2")
NERV = hexrgb("#24131c")
rM = Ruido(seed=91, scale=90.0)
OLHOS_MAR = [np.array([sx * 0.013, 0.005, 0.074]) for sx in (-1, 1)]


def sdf_corpo_mar(P):
    d = ellipsoid(P, (0, 0.0, 0.02), (0.022, 0.02, 0.032))                  # tórax robusto
    d = smin(d, capsule(P, (0, -0.002, -0.01), (0, -0.01, -0.085), 0.02, 0.008), 0.012)   # abdômen
    d = smin(d, ellipsoid(P, (0, 0.0, 0.062), (0.019, 0.019, 0.016)), 0.008)              # cabeça
    d = smin(d, flat(lambda q: ellipsoid(q, (0, 0.002, 0.072), (0.02, 0.019, 0.01)), P, (0, 0.002, 0.072), (1, 1, 0.6)), 0.004)   # escudo facial
    for o in OLHOS_MAR:
        d = smin(d, sphere(P, o, 0.0085), 0.002)                                 # olhos grandes
    d = smin(d, capsule(P, (0, -0.008, 0.076), (0, -0.05, 0.1), 0.0028, 0.0006), 0.002)   # a "lança": peça bucal de seringa
    d = smin(d, capsule(P, (0, -0.01, -0.085), (0, -0.016, -0.11), 0.004, 0.0006), 0.002)  # ovipositor farpado
    for k in range(3):
        z = -0.092 - k * 0.006
        d = smin(d, capsule(P, (0, -0.012, z), (0, -0.002, z - 0.004), 0.0012, 0.0004), 0.001)
    seg = np.abs(np.sin((P[..., 2] + 0.01) * 160)) * (P[..., 2] < -0.01)
    return d - 0.0008 * seg + 0.0004 * rM(P)


def cor_corpo_mar(v, n):
    z = v[:, 2]
    c = mistura(LARANJA, LARANJA_CLARO, np.clip(0.2 + 0.6 * rM(v), 0, 1))
    c = np.where((np.abs(np.sin((z + 0.01) * 80)) < 0.3)[:, None] & (z < -0.01)[:, None], mistura(c, PRETO, 0.55), c)   # anéis
    face = (z > 0.064)
    c = np.where(face[:, None], ESCUDO, c)
    for o in OLHOS_MAR:
        c = np.where((np.linalg.norm(v - o, axis=1) < 0.0095)[:, None], PRETO, c)
    lanca = (v[:, 1] < -0.012) & (z > 0.075)
    c = np.where(lanca[:, None], PRETO, c)
    return np.where((z < -0.088)[:, None], PRETO, c)


def pernas_mar():
    M = Malha()
    for k, z in enumerate((0.036, 0.02, 0.004)):
        for sx in (-1, 1):
            a = np.array([sx * 0.014, -0.012, z])
            joelho = np.array([sx * 0.048, 0.0, z + (0.02 - 0.02 * k)])
            pe = np.array([sx * 0.075, -0.045, z + (0.03 - 0.035 * k)])
            tubo(M, [a, (a + joelho) / 2 + np.array([0, 0.004, 0]), joelho], [0.0045, 0.0042, 0.0035],
                 lambda tt, aa, p: mistura(LARANJA, PRETO, 0.3 + 0.5 * tt), lados=5)          # coxa vermelha
            tubo(M, [joelho, (joelho + pe) / 2, pe], [0.0032, 0.0028, 0.0016], lambda tt, aa, p: PRETO, lados=5)
    return M.trimesh()


def sdf_asa_mar(sx):
    def f(P):
        q = P * np.array([sx, 1, 1])                                            # trabalha sempre no lado +x
        x, y, z = q[..., 0], q[..., 1], q[..., 2]
        ante = flat(lambda r: capsule(r, (0.012, 0.012, 0.03), (0.165, 0.016, 0.045), 0.03, 0.018), q, (0.09, 0.014, 0.035), (1, 0.12, 1))
        post = flat(lambda r: ellipsoid(r, (0.07, 0.01, -0.02), (0.065, 0.05, 0.05)), q, (0.07, 0.01, -0.02), (1, 0.12, 1))
        d = smin(ante, post, 0.01)
        return smax(d, -(x - 0.008), 0.004)
    return f


def cor_asa_mar(sx):
    def f(v, n):
        q = v * np.array([sx, 1, 1])
        x, z = q[:, 0], q[:, 2]
        frente = z > 0.012
        c = np.where(frente[:, None], mistura(ASA_MAG, LARANJA, np.clip(x * 5 - 0.2, 0, 0.6)), ASA_AZUL)
        nerv = (np.abs(np.sin(np.arctan2(z - 0.0, x) * 9)) < 0.1) | (np.abs(np.sin(np.hypot(x, z) * 55)) < 0.07)
        c = np.where(nerv[:, None], NERV, c)                                       # nervuras escuras
        borda = (np.abs(np.sin(np.hypot(x - 0.02, z) * 140)) < 0.2) & (np.hypot(x, z) > 0.12)
        c = np.where(borda[:, None], mistura(c, hexrgb("#f4e6d0"), 0.5), c)       # pintinhas claras na margem
        return c
    return f


def main():
    jac = {"Torre": torre(), "Espiga": espiga(), "Flores": flores(), "Ninhos": ninhos(), "Boias": boias(), "Raizes": raizes()}
    tris = exportar(jac, os.path.join(SAIDA, "jacinto.glb"))
    exportar(jac, os.path.join(SAIDA, "jacinto_roblox.glb"), roblox=True)
    print("OK -> jacinto.glb", tris, "triângulos")
    for nome, m in jac.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}),  tris={len(m.faces)}")
    corpo = pintar(esculpir(sdf_corpo_mar, (-0.04, -0.06, -0.13), (0.04, 0.035, 0.11), 0.0012, 1400), cor_corpo_mar)
    corpo = trimesh.util.concatenate([corpo, pernas_mar()])
    _ = corpo.vertex_normals
    mar = {"Corpo": corpo}
    for nome, sx in (("AsaE", -1), ("AsaD", 1)):
        lo = np.array([min(0, sx * 0.2), -0.01, -0.08])
        hi = np.array([max(0, sx * 0.2), 0.04, 0.09])
        mar[nome] = pintar(esculpir(sdf_asa_mar(sx), lo, hi, 0.0009, 1400), cor_asa_mar(sx))
    tris = exportar(mar, os.path.join(SAIDA, "mariposa.glb"))
    exportar(mar, os.path.join(SAIDA, "mariposa_roblox.glb"), roblox=True)
    print("OK -> mariposa.glb", tris, "triângulos")
    for nome, m in mar.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}),  tris={len(m.faces)}")


if __name__ == "__main__":
    main()
