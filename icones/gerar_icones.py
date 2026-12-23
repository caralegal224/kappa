"""Ícones dos botões do jogo (mordida, subir, descer, foto, caderno, pausa), desenhados por código.
Brancos com contorno escuro suave, 256x256, fundo transparente. Rode: python icones/gerar_icones.py
"""
import math, os
from PIL import Image, ImageDraw, ImageFilter

N = 256
SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "saida")
os.makedirs(SAIDA, exist_ok=True)


def novo():
    return Image.new("L", (N * 4, N * 4), 0)   # desenha em 4x e reduz (bordas suaves)


def salvar(mask, nome):
    m = mask.resize((N, N), Image.LANCZOS)
    sombra = m.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(4))
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    img.paste((20, 24, 20, 150), (0, 0), sombra)
    img.paste((255, 250, 235, 255), (0, 0), m)
    img.save(os.path.join(SAIDA, nome + ".png"))


def mordida():
    # cabeça de tartaruga de perfil com o bico bem aberto (gancho em cima) e três traços de "nhac"
    m = novo(); d = ImageDraw.Draw(m); s = 4
    cabeca = [(24, 92), (70, 60), (130, 52), (186, 62), (222, 92), (232, 120), (214, 136), (204, 118),
              (176, 104), (120, 112), (90, 122), (60, 124), (24, 120)]
    d.polygon([(x * s, y * s) for x, y in cabeca], fill=255)
    baixo = [(40, 148), (96, 150), (150, 156), (186, 168), (190, 184), (150, 192), (90, 194), (40, 180)]
    d.polygon([(x * s, y * s) for x, y in baixo], fill=255)
    d.rectangle([(24 * s, 120 * s), (60 * s, 180 * s)], fill=255)        # a "nuca" que liga as mandíbulas
    d.ellipse([(124 * s, 70 * s), (146 * s, 92 * s)], fill=0)            # olho
    for a in (-28, 0, 28):                                                # traços de impacto na frente
        r0, r1 = 34, 58
        c = (214, 152); ang = math.radians(a)
        d.line([((c[0] + math.cos(ang) * r0) * s, (c[1] + math.sin(ang) * r0) * s),
                ((c[0] + math.cos(ang) * r1) * s, (c[1] + math.sin(ang) * r1) * s)], fill=255, width=12 * s)
    return m


def seta(cima=True):
    m = novo(); d = ImageDraw.Draw(m); s = 4
    pts = [(128, 34), (210, 122), (160, 122), (160, 200), (96, 200), (96, 122), (46, 122)]
    if not cima:
        pts = [(x, 256 - y) for x, y in pts]
    d.polygon([(x * s, y * s) for x, y in pts], fill=255)
    # ondinhas (a linha d'água)
    y0 = 224 if cima else 32
    for k in range(3):
        x = 52 + k * 56
        d.arc([(x * s, (y0 - 14) * s), ((x + 48) * s, (y0 + 14) * s)], 200 if cima else 20, 340 if cima else 160, fill=255, width=10 * s)
    return m


def foto():
    m = novo(); d = ImageDraw.Draw(m); s = 4
    d.rounded_rectangle([(30 * s, 76 * s), (226 * s, 206 * s)], radius=24 * s, fill=255)
    d.rectangle([(86 * s, 54 * s), (150 * s, 80 * s)], fill=255)
    d.ellipse([(84 * s, 98 * s), (172 * s, 186 * s)], fill=0)
    d.ellipse([(102 * s, 116 * s), (154 * s, 168 * s)], fill=255)
    d.ellipse([(186 * s, 92 * s), (206 * s, 112 * s)], fill=0)
    return m


def caderno():
    m = novo(); d = ImageDraw.Draw(m); s = 4
    d.polygon([(x * s, y * s) for x, y in [(30, 60), (124, 76), (124, 214), (30, 198)]], fill=255)
    d.polygon([(x * s, y * s) for x, y in [(132, 76), (226, 60), (226, 198), (132, 214)]], fill=255)
    for k in range(4):   # linhas do texto
        y = 104 + k * 24
        d.line([(48 * s, (y - 4) * s), (108 * s, (y + 6) * s)], fill=0, width=6 * s)
        d.line([(148 * s, (y + 6) * s), (208 * s, (y - 4) * s)], fill=0, width=6 * s)
    return m


def pausa():
    m = novo(); d = ImageDraw.Draw(m); s = 4
    d.rounded_rectangle([(70 * s, 50 * s), (112 * s, 206 * s)], radius=10 * s, fill=255)
    d.rounded_rectangle([(144 * s, 50 * s), (186 * s, 206 * s)], radius=10 * s, fill=255)
    return m


for nome, f in [("mordida", mordida), ("subir", lambda: seta(True)), ("descer", lambda: seta(False)),
                ("foto", foto), ("caderno", caderno), ("pausa", pausa)]:
    salvar(f(), nome)
    print("ok", nome)
