"""Gera o modelo 3D dos Thrells (Lustrocaris spp.) em peças animáveis, nas quatro espécies.

Referências: lâminas do Dossiê de Kappa (Episódio III). Um Triops pequeno e veloz: escudo pontudo
na frente, com quilha, olhos compostos e um ocelo; braços laterais longos, como remos, que terminam
em lâminas com gancho; uma estrela de patas nadadoras sob o abdômen; abdômen segmentado e uma cauda
em âncora. A carapaça é reflexiva (cristais microscópicos de cobre e ferro).
Espécies (só muda a pintura): Cobre (turquesa com faixas cor de cobre), Ferroso (laranja e vermelho
com manchas violeta), Patinado (azul e turquesa com manchas laranja) e Esmeralda (verde).

Unidades em metros, frente para +Z, Y para cima. Cerca de 0,56 m do bico à cauda.
Peças (por espécie, com sufixo _cobre, _ferroso, _patinado, _esmeralda):
  Escudo, RemoE, RemoD, PatasE, PatasD, Abdomen1, Abdomen2 (com a cauda).
Rode:  python modelos/gerar_threll.py  ->  modelos/saida/threll.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from escultor import (Ruido, capsule, ellipsoid, esculpir, exportar, flat, hexrgb, mistura, pintar,
                      smax, smin, sphere, union)

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)

# pivôs (usados também pelo jogo)
A1 = np.array([0.0, 0.0, -0.06])     # abdômen 1 (sai sob o escudo)
A2 = np.array([0.0, 0.0, -0.2])      # abdômen 2 + cauda
REMO = {"RemoE": -1, "RemoD": 1}     # pivô em (sx*0.03, 0.004, -0.07)
PATAS = {"PatasE": -1, "PatasD": 1}  # pivô em (sx*0.012, -0.014, -0.125)

rA = Ruido(seed=31, scale=220.0)
rB = Ruido(seed=32, scale=90.0)
rC = Ruido(seed=33, scale=520.0)

ESPECIES = {
    "cobre":     dict(base="#2c9893", base2="#55c3b2", mancha="#dc8632", borda="#b4ecd6", remo="#33a49b", cauda="#dc8632"),
    "ferroso":   dict(base="#d0502a", base2="#ec7a3a", mancha="#8a5ac6", borda="#f6b078", remo="#c3381f", cauda="#8a5ac6"),
    "patinado":  dict(base="#3a7cd0", base2="#36b6c2", mancha="#e49a3c", borda="#a6dcf4", remo="#3aa0d2", cauda="#36b6c2"),
    "esmeralda": dict(base="#27a674", base2="#4fcaa6", mancha="#2f8a9e", borda="#c0f2ca", remo="#34b88e", cauda="#4fcaa6"),
}
VENTRE = hexrgb("#d9d2b2")
OLHO = hexrgb("#0d0f12")
OLHOS = [np.array([sx * 0.02, 0.036, 0.128]) for sx in (-1, 1)]
OCELO = np.array([0.0, 0.041, 0.112])


# ============================================================================= escudo (carapaça + cabeça)
def sdf_escudo(P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    d = ellipsoid(P, (0, 0.006, 0.065), (0.098, 0.036, 0.15))           # cúpula achatada
    d = smax(d, -(y + 0.004), 0.01)                                     # base reta (o escudo cobre o corpo)
    d = smin(d, ellipsoid(P, (0, -0.002, 0.065), (0.101, 0.006, 0.153)), 0.008)   # aba fina na borda
    d = smax(d, np.abs(x) * 0.8 + (z - 0.205) * 0.6, 0.025)             # frente pontuda e arredondada
    d = smax(d, -capsule(P, (0, 0.0, -0.12), (0, 0.0, -0.06), 0.032), 0.012)   # entalhe traseiro
    d = smin(d, ellipsoid(P, (0, -0.012, 0.04), (0.045, 0.022, 0.12)), 0.012)  # corpo sob o escudo
    d = smin(d, capsule(P, (0, 0.04, 0.17), (0, 0.043, -0.03), 0.0035), 0.006)  # quilha
    for o in OLHOS:
        d = smin(d, sphere(P, o, 0.0095), 0.004)                        # olhos compostos
    d = smin(d, sphere(P, OCELO, 0.0042), 0.002)                        # ocelo
    # sulcos rasos: em leque a partir da quilha e um contorno paralelo à borda
    r = np.sqrt((x / 0.098) ** 2 + ((z - 0.065) / 0.15) ** 2)
    d += 0.0012 * (np.abs(np.sin(np.arctan2(x, z - 0.02) * 7)) < 0.12) * (y > 0.02)
    d += 0.0015 * (np.abs(r - 0.78) < 0.03)
    for sx in (-1, 1):                                                  # antênulas curtas
        d = smin(d, capsule(P, (sx * 0.012, -0.008, 0.17), (sx * 0.03, -0.01, 0.215), 0.0025, 0.0012), 0.003)
    return d + 0.0008 * rC(P)


def cor_escudo(e):
    base, base2, mancha, borda = (hexrgb(e[k]) for k in ("base", "base2", "mancha", "borda"))
    def f(v, n):
        x, y, z = v[:, 0], v[:, 1], v[:, 2]
        c = mistura(base, base2, 0.15 + 0.5 * rB(v))
        c = np.where((rA(v) > 0.15)[:, None], mistura(c, mancha, 0.88), c)               # manchas
        faixa = (np.abs(np.sin((z - 0.02) * 70)) < 0.25) & (np.abs(x) > 0.02)            # faixas transversais
        c = np.where((faixa & (rB(v * 1.7) > -0.15))[:, None], mistura(c, mancha, 0.72), c)
        c = np.where((np.abs(x) < 0.006)[:, None], mistura(c, mancha, 0.6), c)           # quilha marcada
        r = np.sqrt((x / 0.098) ** 2 + ((z - 0.065) / 0.15) ** 2)
        c = np.where((r > 0.92)[:, None], mistura(c, borda, 0.55), c)                      # borda clara, cintilante
        c = mistura(c, np.ones(3), 0.18 * np.clip(rC(v) - 0.4, 0, 1) * 3)               # brilhos (cristais)
        c = np.where((n[:, 1] < -0.3)[:, None], VENTRE, c)
        for o in OLHOS:
            c = np.where((np.linalg.norm(v - o, axis=1) < 0.0105)[:, None], OLHO, c)
        c = np.where((np.linalg.norm(v - OCELO, axis=1) < 0.005)[:, None], OLHO, c)
        return c
    return f


# ============================================================================= remos laterais
def pts_remo(sx):
    a = np.array([sx * 0.02, 0.004, -0.07])
    b = np.array([sx * 0.095, 0.004, -0.072])
    tip = np.array([sx * 0.168, 0.004, -0.088])
    hook = np.array([sx * 0.176, 0.004, -0.122])
    return a, b, tip, hook


def sdf_remo(sx):
    a, b, tip, hook = pts_remo(sx)
    def f(P):
        d = capsule(P, a, b, 0.0075, 0.0055)                                         # haste
        lam = flat(lambda q: capsule(q, b, tip, 0.012, 0.022), P, (b + tip) / 2, (1, 0.22, 1))   # lâmina
        d = smin(d, lam, 0.008)
        gan = flat(lambda q: capsule(q, tip, hook, 0.014, 0.003), P, tip, (1, 0.3, 1))           # gancho
        d = smin(d, gan, 0.006)
        d = smin(d, capsule(P, b, b + np.array([sx * 0.0, 0, 0.02]), 0.004, 0.002), 0.004)    # esporão
        d += 0.0006 * (np.abs(np.sin(P[..., 0] * 260)) < 0.2)                                 # nervuras
        return d + 0.0004 * rC(P)
    return f


def cor_remo(e, sx):
    a, b, tip, hook = pts_remo(sx)
    remo, mancha, borda = hexrgb(e["remo"]), hexrgb(e["mancha"]), hexrgb(e["borda"])
    def f(v, n):
        x = np.abs(v[:, 0])
        c = mistura(remo, hexrgb(e["base2"]), 0.1 + 0.4 * rB(v))
        c = np.where((np.abs(np.sin(x * 120)) < 0.35)[:, None], mistura(c, mancha, 0.75), c)    # anéis
        c = np.where((x > 0.15)[:, None], mistura(c, borda, 0.45), c)
        return c
    return f


# ============================================================================= patas nadadoras (estrela)
def raios_patas(sx):
    o = np.array([sx * 0.012, -0.014, -0.125])
    out = []
    for ang in (-65, -25, 15, 55):
        a = np.radians(ang)
        dirv = np.array([sx * np.cos(a), -0.45, np.sin(a)])
        dirv /= np.linalg.norm(dirv)
        out.append((o, o + dirv * 0.05))
    return out


def sdf_patas(sx):
    def f(P):
        ds = []
        for a, b in raios_patas(sx):
            ds.append(capsule(P, a, b, 0.0034, 0.0016))
            m = a + (b - a) * 0.65
            ds.append(flat(lambda q: ellipsoid(q, m, (0.008, 0.008, 0.008)), P, m, (1, 0.35, 1)))   # filopódio
        return union(ds, 0.003)
    return f


def cor_patas(e):
    def f(v, n):
        return mistura(VENTRE, hexrgb(e["base2"]), 0.35 + 0.3 * rB(v))
    return f


# ============================================================================= abdômen e cauda em âncora
def sdf_abd1(P):
    z = P[..., 2]
    d = capsule(P, A1 + (0, -0.002, 0.02), A2, 0.023, 0.017)
    d -= 0.0022 * np.abs(np.sin((z - A1[2]) * 160))                     # segmentos
    return d + 0.0005 * rC(P)


def cauda_pts(sx):
    base = np.array([0.0, 0.0, -0.335])
    bar = np.array([sx * 0.074, 0.0, -0.342])
    ponta = np.array([sx * 0.088, 0.0, -0.292])
    return base, bar, ponta


def sdf_abd2(P):
    z = P[..., 2]
    d = capsule(P, A2 + (0, 0, 0.01), (0, 0, -0.335), 0.017, 0.009)
    d -= 0.0018 * np.abs(np.sin((z - A2[2]) * 170)) * (z > -0.32)
    for sx in (-1, 1):
        base, bar, ponta = cauda_pts(sx)
        d = smin(d, flat(lambda q: capsule(q, base, bar, 0.012, 0.009), P, (base + bar) / 2, (1, 0.3, 1)), 0.006)
        d = smin(d, flat(lambda q: capsule(q, bar, ponta, 0.011, 0.002), P, bar, (1, 0.3, 1)), 0.005)
        d = smin(d, capsule(P, (sx * 0.008, 0, -0.34), (sx * 0.02, 0, -0.39), 0.003, 0.0012), 0.003)   # cercos
    return d + 0.0005 * rC(P)


def cor_abd(e):
    base, mancha, cauda, borda = (hexrgb(e[k]) for k in ("base", "mancha", "cauda", "borda"))
    def f(v, n):
        x, z = v[:, 0], v[:, 2]
        c = mistura(base, hexrgb(e["base2"]), 0.15 + 0.45 * rB(v))
        anel = np.abs(np.sin((z - A1[2]) * 80)) < 0.4
        c = np.where(anel[:, None], mistura(c, mancha, 0.85), c)
        c = np.where((n[:, 1] < -0.4)[:, None], mistura(c, VENTRE, 0.6), c)
        leque = (z < -0.325) & (np.abs(x) > 0.02)
        c = np.where(leque[:, None], mistura(cauda, borda, np.clip((np.abs(x) - 0.05) * 25, 0, 0.7)), c)
        return c
    return f


def main():
    print("esculpindo…")
    geo = {"Escudo": esculpir(sdf_escudo, (-0.12, -0.04, -0.12), (0.12, 0.06, 0.24), 0.0022, 4200)}
    for nome, sx in REMO.items():
        lo, hi = np.array([min(0, sx * 0.2), -0.02, -0.14]), np.array([max(0, sx * 0.2), 0.03, -0.04])
        geo[nome] = esculpir(sdf_remo(sx), lo, hi, 0.0013, 1300)
    for nome, sx in PATAS.items():
        lo, hi = np.array([min(0, sx * 0.07), -0.06, -0.19]), np.array([max(0, sx * 0.07), 0.0, -0.06])
        geo[nome] = esculpir(sdf_patas(sx), lo, hi, 0.0009, 900)
    geo["Abdomen1"] = esculpir(sdf_abd1, (-0.035, -0.035, -0.215), (0.035, 0.035, -0.03), 0.0015, 1400)
    geo["Abdomen2"] = esculpir(sdf_abd2, (-0.11, -0.03, -0.4), (0.11, 0.03, -0.18), 0.0012, 1900)

    partes = {}
    for esp, e in ESPECIES.items():
        cores = {"Escudo": cor_escudo(e), "Abdomen1": cor_abd(e), "Abdomen2": cor_abd(e)}
        for nome, sx in REMO.items():
            cores[nome] = cor_remo(e, sx)
        for nome in PATAS:
            cores[nome] = cor_patas(e)
        for nome, m in geo.items():
            partes[f"{nome}_{esp}"] = pintar(m.copy(), cores[nome])
    tris = exportar(partes, os.path.join(SAIDA, "threll.glb"))
    exportar(partes, os.path.join(SAIDA, "threll_roblox.glb"), roblox=True)   # cores em sRGB para o Roblox
    print("OK -> modelos/saida/threll.glb", tris, "triângulos (", tris // 4, "por Threll )")
    if "--previa" in sys.argv:   # as quatro espécies lado a lado, só para a imagem de prévia
        desloc = {"cobre": -0.6, "ferroso": -0.2, "patinado": 0.2, "esmeralda": 0.6}
        prev = {}
        for nome, m in partes.items():
            q = m.copy()
            q.apply_translation([desloc[nome.split("_")[-1]], 0, 0])
            _ = q.vertex_normals   # garante que as normais vão para o arquivo
            prev[nome] = q
        exportar(prev, os.path.join(SAIDA, "threll-previa.glb"))
    for nome, m in geo.items():
        b = m.bounds
        c = (b[0] + b[1]) / 2
        print(f"  {nome:9s} centro=({c[0]:.4f},{c[1]:.4f},{c[2]:.4f}) tris={len(m.faces)}")


if __name__ == "__main__":
    main()
