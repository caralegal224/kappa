"""Escultor: modelagem por campos de distância (SDF) para as criaturas de Kappa.

Cada peça é descrita como uma função de distância: negativa dentro, positiva fora.
Formas simples (elipsoides, cápsulas que afinam, cones) são fundidas com uniões suaves,
como argila, e a superfície é extraída com marching cubes. Depois a malha é simplificada,
pintada por vértice e exportada em .glb (glTF binário), formato aceito pelo Roblox.
"""
import os

import numpy as np
import trimesh
from scipy import ndimage
from skimage import measure

try:
    import fast_simplification
except ImportError:  # pragma: no cover
    fast_simplification = None


# ----------------------------------------------------------------------------- primitivas
def ellipsoid(p, c, r):
    """Elipsoide (aproximação de distância boa o bastante para uniões suaves)."""
    q = (p - np.asarray(c)) / np.asarray(r)
    k0 = np.linalg.norm(q, axis=-1)
    k1 = np.linalg.norm(q / np.asarray(r), axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)


def sphere(p, c, r):
    return np.linalg.norm(p - np.asarray(c), axis=-1) - r


def capsule(p, a, b, ra, rb=None):
    """Cápsula de a até b, com raio que vai de ra (em a) até rb (em b)."""
    rb = ra if rb is None else rb
    a, b = np.asarray(a, float), np.asarray(b, float)
    pa, ba = p - a, b - a
    h = np.clip((pa @ ba) / (ba @ ba), 0.0, 1.0)
    d = np.linalg.norm(pa - h[..., None] * ba, axis=-1)
    return d - (ra + (rb - ra) * h)


def flat(fn, p, c, scale):
    """Aplica uma forma num espaço esticado (para achatar nadadeiras, bicos etc.)."""
    c = np.asarray(c, float)
    s = np.asarray(scale, float)
    return fn((p - c) / s + c) * s.min()


def box(p, c, half, rr=0.0):
    q = np.abs(p - np.asarray(c)) - np.asarray(half) + rr
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(axis=-1), 0) - rr


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def union(ds, k):
    out = ds[0]
    for d in ds[1:]:
        out = smin(out, d, k)
    return out


# ----------------------------------------------------------------------------- ruído suave 3D
class Ruido:
    """Ruído suave e determinístico: grade aleatória filtrada e interpolada."""

    def __init__(self, seed=1, n=48, scale=1.0, sigma=1.5):
        rng = np.random.default_rng(seed)
        g = rng.standard_normal((n, n, n))
        self.g = ndimage.gaussian_filter(g, sigma, mode="wrap")
        self.g /= np.abs(self.g).max()
        self.n, self.scale = n, scale

    def __call__(self, p):
        q = (np.asarray(p) * self.scale) % self.n
        coords = q.reshape(-1, 3).T
        v = ndimage.map_coordinates(self.g, coords, order=1, mode="wrap")
        return v.reshape(np.asarray(p).shape[:-1])


# ----------------------------------------------------------------------------- malha
def esculpir(sdf, lo, hi, voxel, alvo_tris=None):
    """Amostra o campo numa grade e extrai a superfície. Devolve um trimesh.Trimesh."""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / voxel).astype(int) + 1
    xs = [lo[i] + np.arange(n[i]) * voxel for i in range(3)]
    X, Y, Z = np.meshgrid(*xs, indexing="ij")
    P = np.stack([X, Y, Z], axis=-1)
    vol = sdf(P)
    verts, faces, _, _ = measure.marching_cubes(vol, level=0.0, spacing=(voxel, voxel, voxel))
    verts += lo
    if alvo_tris:   # KAPPA_DETALHE=0.5 gera os modelos com metade dos triângulos (mais leves no celular)
        alvo_tris = int(alvo_tris * float(os.environ.get("KAPPA_DETALHE", "1")))
    if alvo_tris and fast_simplification is not None and len(faces) > alvo_tris:
        verts, faces = fast_simplification.simplify(verts.astype(np.float32), faces.astype(np.int32),
                                                    target_reduction=1 - alvo_tris / len(faces))
    m = trimesh.Trimesh(vertices=verts, faces=faces, process=True)
    trimesh.smoothing.filter_taubin(m, iterations=6)
    m.fix_normals()
    # garante normais apontando para fora (volume positivo)
    if m.volume < 0:
        m.invert()
    return m


def pintar(mesh, fn):
    """fn(posições, normais) -> cores RGB em 0..1 por vértice."""
    rgb = np.clip(fn(mesh.vertices, mesh.vertex_normals), 0, 1)
    rgb = rgb ** 2.2  # o glTF guarda cores de vértice em escala linear
    rgba = np.concatenate([rgb, np.ones((len(rgb), 1))], axis=1)
    mesh.visual = trimesh.visual.ColorVisuals(mesh, vertex_colors=(rgba * 255).astype(np.uint8))
    return mesh


def hexrgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def mistura(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + b * t


def exportar(partes, caminho, roblox=False):
    """partes: dict nome -> malha (coordenadas do modelo). Cada uma vira um nó do glTF.

    roblox=True grava as cores de vértice já em sRGB: o Roblox mostra a cor de vértice como está,
    sem converter de linear, e com as cores lineares do glTF o modelo fica escuro e avermelhado.
    """
    cena = trimesh.Scene()
    for nome, m in partes.items():
        if roblox:
            m = m.copy()
            vc = np.asarray(m.visual.vertex_colors, dtype=float) / 255.0
            vc[:, :3] = vc[:, :3] ** (1 / 2.2)
            _ = m.vertex_normals
            m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=(vc * 255).round().astype(np.uint8))
        cena.add_geometry(m, node_name=nome, geom_name=nome)
    cena.export(caminho)
    tris = sum(len(m.faces) for m in partes.values())
    return tris
