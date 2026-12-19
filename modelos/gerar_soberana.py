"""Gera o modelo 3D da Soberana do Pântano (Asclepias regalis), planta gigante e imóvel.

Referências: Dossiê de Kappa (Episódios III, VI e VII). "Planta enorme cujas raízes descem ao
leito e abrigam vida aquática"; "as gigantes de dez metros"; "um labirinto de raízes pretas e
roxas"; tóxica. O ícone mostra caules verdes em arco, uma grande flor-estrela roxa no topo e uma
bola roxa pendurada. Asclepias é o gênero das serralhas-de-leite: folhas lanceoladas em pares,
buquês esféricos de florzinhas estreladas (5 pétalas dobradas e uma coroa no centro) e vagens em
gota.

Feita por geometria procedural (não por voxels): raízes e caules são tubos varridos ao longo de
curvas; folhas são superfícies com nervura central, curvadas pela gravidade e com as duas faces;
flores são estrelas de 5 pétalas em buquês. Unidades em metros; y = 0 é a linha d'água: as raízes
descem até y = -7 (o que passar do leito fica enterrado) e a flor-coroa chega a uns 10 m.
Peças: Raizes, Caule, Folhas, FolhasAgua, Flores, Vagens.
Rode:  python modelos/gerar_soberana.py  ->  modelos/saida/soberana.glb (web) e soberana_roblox.glb
"""
import os
import sys

import numpy as np
import trimesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import exportar, hexrgb, mistura

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)
rng = np.random.default_rng(42)

RAIZ = hexrgb("#1b261d")
RAIZ_ROXA = hexrgb("#45264a")
RAIZ_PONTA = hexrgb("#5a3d58")
CAULE = hexrgb("#4d7a31")
CAULE_CLARO = hexrgb("#7ea54a")
CAULE_BASE = hexrgb("#2f3f2a")
FOLHA = hexrgb("#4a8636")
FOLHA_CLARA = hexrgb("#7fb04e")
FOLHA_BAIXO = hexrgb("#5d6e43")
NERVURA = hexrgb("#c6d99a")
FOLHA_ROXA = hexrgb("#5b3a5e")
PETALA = hexrgb("#a24ac6")
PETALA_CLARA = hexrgb("#d78cf0")
COROA = hexrgb("#f3a9e4")
CENTRO = hexrgb("#f8e2a0")
VAGEM = hexrgb("#7b4a8c")
VAGEM_VERDE = hexrgb("#6c8a4a")


# ============================================================================= utilidades de malha
class Malha:
    def __init__(self):
        self.v, self.f, self.c = [], [], []
        self.n = 0

    def add(self, v, f, c):
        self.v.append(np.asarray(v, float))
        self.f.append(np.asarray(f, int) + self.n)
        self.c.append(np.asarray(c, float))
        self.n += len(v)

    def trimesh(self):
        v = np.concatenate(self.v)
        f = np.concatenate(self.f)
        c = np.clip(np.concatenate(self.c), 0, 1) ** 2.2        # o glTF guarda cores lineares
        rgba = np.concatenate([c, np.ones((len(c), 1))], axis=1)
        m = trimesh.Trimesh(vertices=v, faces=f, process=False)
        m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=(rgba * 255).astype(np.uint8))
        _ = m.vertex_normals
        return m


def bezier(p, n):
    p = np.asarray(p, float)
    t = np.linspace(0, 1, n)[:, None]
    k = len(p) - 1
    from math import comb
    return sum(comb(k, i) * (1 - t) ** (k - i) * t ** i * p[i] for i in range(k + 1))


def tubo(M, pts, raios, cor_fn, lados=8, tampa=True):
    """Tubo varrido ao longo de pts (N,3), com raio por ponto e cor por (t, ângulo)."""
    pts = np.asarray(pts, float)
    N = len(pts)
    tang = np.gradient(pts, axis=0)
    tang /= np.linalg.norm(tang, axis=1, keepdims=True) + 1e-9
    # referenciais por transporte paralelo
    up = np.array([0.0, 0.0, 1.0]) if abs(tang[0][1]) > 0.9 else np.array([0.0, 1.0, 0.0])
    nrm = np.cross(tang[0], up)
    nrm /= np.linalg.norm(nrm)
    verts, cores = [], []
    for i in range(N):
        if i > 0:
            nrm = nrm - tang[i] * (nrm @ tang[i])
            nrm /= np.linalg.norm(nrm) + 1e-9
        bi = np.cross(tang[i], nrm)
        for j in range(lados):
            a = j / lados * 2 * np.pi
            d = np.cos(a) * nrm + np.sin(a) * bi
            verts.append(pts[i] + d * raios[i])
            cores.append(cor_fn(i / (N - 1), a, pts[i] + d * raios[i]))
    faces = []
    for i in range(N - 1):
        for j in range(lados):
            a, b = i * lados + j, i * lados + (j + 1) % lados
            c, d = a + lados, b + lados
            faces += [[a, b, c], [b, d, c]]          # faces para fora (antes ficavam para dentro)
    if tampa:
        # tampa na ponta e também no começo: sem ela, de cima ou de baixo o tubo parecia um anel oco
        verts.append(pts[-1] + tang[-1] * raios[-1] * 0.5)
        cores.append(cores[-1])
        k = len(verts) - 1
        base = (N - 1) * lados
        faces += [[base + j, base + (j + 1) % lados, k] for j in range(lados)]
        verts.append(pts[0] - tang[0] * raios[0] * 0.5)
        cores.append(cores[0])
        k = len(verts) - 1
        faces += [[j, k, (j + 1) % lados] for j in range(lados)]
    M.add(verts, faces, cores)


def superficie(M, P, cor, dupla=True, esp=0.01):
    """Grade de pontos P (U,V,3) vira malha; com dupla=True ganha o verso (folhas finas)."""
    U, V = P.shape[:2]
    verts = P.reshape(-1, 3)
    cores = cor.reshape(-1, 3)
    faces = []
    for i in range(U - 1):
        for j in range(V - 1):
            a, b, c, d = i * V + j, i * V + j + 1, (i + 1) * V + j, (i + 1) * V + j + 1
            faces += [[a, c, b], [b, c, d]]
    M.add(verts, faces, cores)
    if dupla:
        # verso: mesma grade, levemente deslocada pela normal, com as faces invertidas
        tmp = trimesh.Trimesh(vertices=verts, faces=np.array(faces), process=False)
        vn = tmp.vertex_normals
        M.add(verts - vn * esp, [[a, b, c] for a, c, b in faces], cores * 0.85)


# ============================================================================= raízes (labirinto preto e roxo)
def raizes():
    M = Malha()
    nr = 16
    for k in range(nr):
        ang = k / nr * 2 * np.pi + rng.uniform(-0.2, 0.2)
        rb = rng.uniform(2.2, 4.8)
        base = np.array([np.cos(ang) * rb, -7.2, np.sin(ang) * rb])
        topo = np.array([np.cos(ang) * 0.25, 0.4, np.sin(ang) * 0.25])
        torce = rng.uniform(0.6, 1.4) * (1 if k % 2 else -1)       # raízes se enroscam umas nas outras
        meio1 = np.array([np.cos(ang + torce) * rb * 0.75, -4.8, np.sin(ang + torce) * rb * 0.75])
        meio2 = np.array([np.cos(ang - torce * 0.6) * 0.9, -2.0, np.sin(ang - torce * 0.6) * 0.9])
        pts = bezier([base, meio1, meio2, topo], 46)
        onda = np.sin(np.linspace(0, rng.uniform(5, 9), 46))[:, None] * 0.12
        pts = pts + onda * np.array([np.sin(ang), 0, -np.cos(ang)])
        t = np.linspace(0, 1, 46)
        raios = 0.13 - 0.06 * np.sin(t * np.pi) + 0.03 * t
        roxa = rng.uniform(0.2, 0.8)
        def cor(tt, a, p, roxa=roxa):
            c = mistura(RAIZ, RAIZ_ROXA, np.clip(roxa + 0.25 * np.sin(p[1] * 3 + a * 2), 0, 1))
            return mistura(c, RAIZ_PONTA, np.clip(0.3 - tt, 0, 0.3) * 2)
        tubo(M, pts, raios, cor, lados=7)
        # radicelas finas pendendo das raízes
        for _ in range(3):
            i = rng.integers(8, 38)
            p0 = pts[i]
            d = np.array([rng.uniform(-1, 1), -1.5, rng.uniform(-1, 1)])
            d /= np.linalg.norm(d)
            q = bezier([p0, p0 + d * 0.6 + np.array([0, 0.1, 0]), p0 + d * 1.3], 10)
            tubo(M, q, np.linspace(0.035, 0.01, 10), lambda tt, a, p: mistura(RAIZ_ROXA, RAIZ_PONTA, tt), lados=5)
    return M.trimesh()


# ============================================================================= caule e arcos
def caule_pts():
    return bezier([[0, -0.4, 0], [0.15, 3.0, -0.1], [-0.25, 6.5, 0.2], [0.2, 9.0, 0.1]], 60)


_ARCOS = []


def arcos():
    """Ramos que sobem e se curvam para baixo em arco (o "A" do ícone). Sorteados uma vez só."""
    if _ARCOS:
        return _ARCOS
    tronco = caule_pts()
    out = []
    for k, (h, ang, alto, queda) in enumerate([(2.4, 0.3, 3.0, 2.2), (3.4, 2.4, 2.8, 1.4), (4.4, 4.3, 2.6, 2.4),
                                              (5.4, 1.4, 2.2, 1.6), (6.4, 3.4, 1.8, 2.0)]):
        i = int(h / 9.4 * 59)
        p0 = tronco[i]
        d = np.array([np.cos(ang), 0, np.sin(ang)])
        alcance = rng.uniform(3.6, 4.6)
        pts = bezier([p0, p0 + d * 0.6 + np.array([0, alto, 0]), p0 + d * alcance * 0.9 + np.array([0, alto * 0.9, 0]),
                      p0 + d * alcance + np.array([0, -queda, 0])], 30)
        out.append(pts)
    _ARCOS.extend(out)
    return _ARCOS


def caule():
    M = Malha()
    t = np.linspace(0, 1, 60)
    cor = lambda tt, a, p: mistura(mistura(CAULE_BASE, CAULE, np.clip(p[1] * 0.6 + 0.3, 0, 1)), CAULE_CLARO,
                                   0.35 * (np.abs(np.sin(a * 3)) < 0.3))        # estrias claras
    tubo(M, caule_pts(), 0.42 - 0.3 * t ** 0.7, cor, lados=10)
    for pts in arcos():
        tt = np.linspace(0, 1, len(pts))
        tubo(M, pts, 0.16 - 0.1 * tt, cor, lados=8)
    # pecíolos das flores e das vagens
    for p, alvo in hastes():
        tubo(M, bezier([p, (p + alvo) / 2 + np.array([0, 0.25, 0]), alvo], 8), np.linspace(0.05, 0.03, 8), cor, lados=5)
    return M.trimesh()


# ============================================================================= folhas lanceoladas em pares
def folha(M, base, direcao, L, W, queda, torcao=0.0):
    direcao = direcao / np.linalg.norm(direcao)
    lado = np.cross(direcao, [0, 1, 0])
    if np.linalg.norm(lado) < 1e-4:
        lado = np.array([1.0, 0, 0])
    lado /= np.linalg.norm(lado)
    cima = np.cross(lado, direcao)
    U, Vn = 14, 7
    u = np.linspace(0, 1, U)[:, None]
    v = np.linspace(-1, 1, Vn)[None, :]
    w = W * np.sin(np.pi * np.clip(u, 0, 1)) ** 0.75 * (1 - 0.25 * u)
    P = (base + direcao * (u * L)[..., None] + lado * (v * w)[..., None]
         + cima * ((-np.abs(v) * w * 0.25) - queda * u ** 2 + torcao * v * u * 0.3)[..., None]
         + np.array([0, -1.0, 0]) * (queda * 0.6 * u ** 2)[..., None])
    rel = np.abs(v) + 0 * u
    c = mistura(FOLHA, FOLHA_CLARA, np.clip(0.25 + 0.5 * u + 0.2 * rng.uniform(-1, 1), 0, 1) * np.ones_like(rel))
    c = np.where((rel < 0.12)[..., None], mistura(c, NERVURA, 0.7), c)                 # nervura central
    veia = np.abs(np.sin((u * 9 - rel * 3) * np.pi)) < 0.18
    c = np.where((veia & (rel > 0.2))[..., None], mistura(c, NERVURA, 0.3), c)         # nervuras laterais
    c = np.where((rel > 0.9)[..., None], mistura(c, FOLHA_ROXA, 0.35), c)             # bordas arroxeadas
    superficie(M, P, c, esp=0.012)


def folhas():
    M = Malha()
    tronco = caule_pts()
    for k, i in enumerate(range(12, 56, 7)):                       # pares opostos ao longo do caule
        p = tronco[i]
        ang = k * 1.1
        for s in (1, -1):
            d = np.array([np.cos(ang) * s, 0.5, np.sin(ang) * s])
            folha(M, p, d, rng.uniform(1.6, 2.4), rng.uniform(0.45, 0.65), rng.uniform(0.3, 0.8), rng.uniform(-1, 1))
    for pts in arcos():                                           # folhas pendendo dos arcos
        for i in range(7, 26, 7):
            p = pts[i]
            tg = pts[min(i + 1, len(pts) - 1)] - pts[i - 1]
            lado = np.cross(tg, [0, 1, 0])
            lado /= np.linalg.norm(lado) + 1e-9
            for s in (1, -1):
                folha(M, p, lado * s + np.array([0, -0.3, 0]), rng.uniform(1.0, 1.6), rng.uniform(0.25, 0.4), rng.uniform(0.6, 1.2))
    # coroa de folhas sob a flor do topo
    topo = tronco[-1]
    for k in range(7):
        a = k / 7 * 2 * np.pi
        folha(M, topo - np.array([0, 0.3, 0]), np.array([np.cos(a), 0.15, np.sin(a)]), 1.5, 0.42, 0.9)
    return M.trimesh()


def folhas_agua():
    """Folhas grandes que flutuam ao redor da base (a Gulmar imita estas folhas)."""
    M = Malha()
    for k in range(7):
        a = k / 7 * 2 * np.pi + rng.uniform(-0.3, 0.3)
        r0 = rng.uniform(0.8, 1.6)
        centro = np.array([np.cos(a) * (r0 + 1.0), 0.04, np.sin(a) * (r0 + 1.0)])
        R0 = rng.uniform(0.9, 1.4)
        U, Vn = 10, 24
        rr = np.linspace(0, 1, U)[:, None]
        th = np.linspace(0, 2 * np.pi, Vn)[None, :]
        forma = 1 + 0.18 * np.cos(th * 2) - 0.25 * np.exp(-((th - np.pi) ** 2) * 6)    # oval com um entalhe
        x = centro[0] + np.cos(th + a) * rr * R0 * 1.3 * forma
        z = centro[2] + np.sin(th + a) * rr * R0 * forma
        y = centro[1] + 0.06 * rr ** 2 + 0 * th
        P = np.stack([x, y, z], axis=-1)
        c = mistura(FOLHA, FOLHA_CLARA, np.clip(0.3 + 0.4 * rr + 0.1 * np.sin(th * 7), 0, 1))
        c = np.where((np.abs(np.sin(th * 6)) < 0.08)[..., None], mistura(c, NERVURA, 0.5), c)   # nervuras radiais
        c = np.where((rr > 0.9)[..., None], mistura(c, FOLHA_ROXA, 0.5), c)
        superficie(M, P, c, esp=0.02)
    return M.trimesh()


# ============================================================================= flores (buquês de estrelinhas) e vagens
def hastes():
    """Onde ficam os buquês e as vagens: pontas dos arcos e o topo do caule."""
    out = []
    for k, pts in enumerate(arcos()):
        p = pts[-1]
        out.append((p, p + np.array([0, -0.55 if k % 2 else 0.35, 0])))
    return out


def estrela(M, centro, normal, r, cor_p, cor_c):
    """Florzinha de Asclepias: 5 pétalas pontudas dobradas para trás e a coroa no centro."""
    normal = normal / np.linalg.norm(normal)
    a1 = np.cross(normal, [0, 1, 0]) if abs(normal[1]) < 0.9 else np.cross(normal, [1, 0, 0])
    a1 /= np.linalg.norm(a1)
    a2 = np.cross(normal, a1)
    verts, faces, cores = [centro + normal * r * 0.25], [], [cor_c]
    for k in range(5):
        a = k / 5 * 2 * np.pi
        d = np.cos(a) * a1 + np.sin(a) * a2
        dl = np.cos(a + 0.55) * a1 + np.sin(a + 0.55) * a2
        dr = np.cos(a - 0.55) * a1 + np.sin(a - 0.55) * a2
        ponta = centro + d * r - normal * r * 0.4                  # pétala dobrada para trás
        cap = centro + d * r * 0.2 + normal * r * 0.45             # capuz da coroa (o "chifre" das asclépias)
        i0 = len(verts)
        verts += [centro + dl * r * 0.3, ponta, centro + dr * r * 0.3, cap]
        cores += [cor_p, mistura(cor_p, PETALA_CLARA, 0.6), cor_p, cor_c]
        faces += [[0, i0, i0 + 1], [0, i0 + 1, i0 + 2], [0, i0 + 3, i0]]
    verts = np.array(verts)
    M.add(verts, faces, cores)                                           # frente
    M.add(verts - normal * 0.006, [[a, c, b] for a, b, c in faces], [mistura(np.array(c), FOLHA_BAIXO, 0.3) for c in cores])   # verso


def flores():
    M = Malha()
    buques = [alvo for _, alvo in hastes()]
    for k, b in enumerate(buques):
        if k % 2:                                    # buquês nas pontas pendentes; as outras têm vagens
            continue
        n = 40
        for i in range(n):                           # esfera de florzinhas (distribuição de Fibonacci)
            y = 1 - 2 * (i + 0.5) / n
            r = np.sqrt(1 - y * y)
            a = i * 2.39996
            d = np.array([np.cos(a) * r, y, np.sin(a) * r])
            if d[1] < -0.6:
                continue
            haste_p = b + d * 0.6
            estrela(M, haste_p, d, rng.uniform(0.17, 0.23), mistura(PETALA, PETALA_CLARA, rng.uniform(0, 0.45)), COROA)
            tubo(M, [b, b + d * 0.2, haste_p], [0.012, 0.012, 0.01], lambda tt, a, p: CAULE_CLARO, lados=4, tampa=False)
    # a grande flor-estrela do topo (o ícone): pétalas longas e pontudas em duas voltas
    topo = caule_pts()[-1] + np.array([0, 0.15, 0])
    for volta, (R, inc, nn, off) in enumerate([(1.6, 0.35, 6, 0.0), (1.05, 0.9, 6, 0.5)]):
        for k in range(nn):
            a = (k + off) / nn * 2 * np.pi
            d = np.array([np.cos(a), 0, np.sin(a)])
            lado = np.array([-np.sin(a), 0, np.cos(a)])
            U, Vn = 10, 5
            u = np.linspace(0, 1, U)[:, None]
            v = np.linspace(-1, 1, Vn)[None, :]
            w = 0.32 * R * np.sin(np.pi * np.clip(u * 0.95, 0, 1)) ** 0.6 * (1 - u) ** 0.4
            P = (topo + d * (u * R * np.cos(inc))[..., None] + lado * (v * w)[..., None]
                 + np.array([0, 1, 0]) * (u * R * np.sin(inc) - 0.25 * u ** 2 * R * (1 - inc) + np.abs(v) * w * 0.3)[..., None])
            c = mistura(PETALA, PETALA_CLARA, np.clip(u * 0.9 + 0.1 * (1 - np.abs(v)), 0, 1))
            c = np.where((np.abs(v) < 0.15)[..., None], mistura(c, COROA, 0.5), c)
            superficie(M, P, c, esp=0.015)
    for k in range(5):                                 # coroa e centro da flor grande
        a = k / 5 * 2 * np.pi
        tubo(M, [topo, topo + np.array([np.cos(a) * 0.15, 0.3, np.sin(a) * 0.15])], [0.07, 0.03], lambda tt, a_, p: mistura(COROA, CENTRO, tt), lados=6)
    tubo(M, [topo - np.array([0, 0.05, 0]), topo + np.array([0, 0.22, 0])], [0.12, 0.06], lambda tt, a_, p: CENTRO, lados=8)
    return M.trimesh()


def vagens():
    M = Malha()
    for k, (p, alvo) in enumerate(hastes()):
        if k % 2 == 0:
            continue
        for j in range(2 if k != 3 else 1):
            base = alvo + np.array([0.18 * j, 0, -0.12 * j])
            ponta = base + np.array([0.1, -1.0, 0.05])
            pts = bezier([base, base + np.array([0.15, -0.35, 0]), ponta], 16)
            t = np.linspace(0, 1, 16)
            raios = 0.2 * np.sin(np.pi * np.clip(t * 0.95 + 0.05, 0, 1)) ** 0.7 * (1 - 0.6 * t) + 0.01
            cor = lambda tt, a, q: mistura(mistura(VAGEM_VERDE, VAGEM, np.clip(tt * 1.5, 0, 1)), PETALA_CLARA,
                                           0.25 * (np.abs(np.sin(a * 4)) < 0.2))   # gomos da vagem
            tubo(M, pts, raios, cor, lados=10)
    # a bola roxa do ícone: um buquê fechado, ainda em botão
    b = hastes()[1][1]
    n = 30
    for i in range(n):
        y = 1 - 2 * (i + 0.5) / n
        r = np.sqrt(1 - y * y)
        a = i * 2.39996
        d = np.array([np.cos(a) * r, y, np.sin(a) * r])
        tubo(M, [b + d * 0.25, b + d * 0.36], [0.06, 0.035], lambda tt, a_, q: mistura(VAGEM, PETALA, tt), lados=5)
    return M.trimesh()


def main():
    partes = {"Raizes": raizes(), "Caule": caule(), "Folhas": folhas(), "FolhasAgua": folhas_agua(),
              "Flores": flores(), "Vagens": vagens()}
    tris = exportar(partes, os.path.join(SAIDA, "soberana.glb"))
    exportar(partes, os.path.join(SAIDA, "soberana_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/soberana.glb", tris, "triângulos")
    for nome, m in partes.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome} = V({c[0]:.4f}, {c[1]:.4f}, {c[2]:.4f}),  tris={len(m.faces)}")


if __name__ == "__main__":
    main()
