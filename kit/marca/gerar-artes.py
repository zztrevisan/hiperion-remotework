# Gera as artes do Hiperion RemoteWork a partir do logo oficial (arte/logo-original.jpg):
#   icone.png              aguia branca saindo da tela azul de um monitor azul-marinho
#   hiperion-wordmark*.png o HIPERION recortado do logo original (mesma tipografia), escuro e branco
#   hiperion-remotework*.png  HIPERION com REMOTEWORK embaixo, escuro e branco
#   logo.png / logo_dark.png  icone + HIPERION/REMOTEWORK, 300x60, para a tela inicial do app
#   previa.png             conferencia em fundo claro e escuro
# Uso: python gerar-artes.py   (precisa de Pillow e numpy)
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np

ARTE = Path(__file__).parent / 'arte'
MARINHO = (31, 42, 72)                        # azul-marinho do texto do logo
TELA = ((70, 140, 200), (40, 100, 160))       # degrade da tela, de cima para baixo
CUNHA = (156, 195, 230)                       # a cunha escura da aguia, clareada
K = 4                                         # supersampling

rgb = np.asarray(Image.open(ARTE / 'logo-original.jpg').convert('RGB')).astype(float)
ink = rgb.min(axis=2) < 200

def color_to_alpha(arr):
    a = np.clip(((255 - arr).max(axis=2) / 255) / 0.55, 0, 1)
    a[a < 0.07] = 0
    return a

alpha = color_to_alpha(rgb)
escuro = rgb.mean(axis=2) < 70

# --- aguia: a tela tem exatamente a largura interna do escudo, entao os cortes retos da aguia
#     coincidem com a borda da tela; o corpo e cortado na base, como se saisse do monitor ---
SX0, SX1, SY0, SY1 = 726, 1294, 128, 556
m = np.zeros(ink.shape, bool)
m[SY0:SY1, SX0:SX1] = True
for x in range(SX0, SX1):                     # tira a borda de cima do escudo
    col = np.where(ink[60:300, x])[0] + 60
    if len(col) and col[0] < 175:
        y = col[0]
        while ink[y + 1, x]:
            y += 1
        m[:y + 4, x] = False
m[520:, 1250:] = False                        # ponta da cauda que sobraria no canto da tela

camada = np.zeros(ink.shape + (4,), np.uint8)
camada[..., :3] = np.where(escuro[..., None], CUNHA, (255, 255, 255))
camada[..., 3] = (alpha * m * 255).astype(np.uint8)
OX, OY = SX0 - 200, 60
aguia = Image.fromarray(camada, 'RGBA').crop((OX, OY, SX1 + 200, OY + 760))

# --- monitor desenhado em 4x ---
B, QUEIXO = 30, 50
W, H = aguia.width * K, aguia.height * K
mon = Image.new('RGBA', (W, H))
d = ImageDraw.Draw(mon)
def s(*v):
    return [int((p - (OX if i % 2 == 0 else OY)) * K) for i, p in enumerate(v)]
d.rounded_rectangle(s(SX0 - B, SY0 - B, SX1 + B, SY1 + QUEIXO), radius=40 * K, fill=MARINHO)
x0, y0, x1, y1 = s(SX0, SY0, SX1, SY1)
grad = Image.new('RGBA', (1, 256))
for i in range(256):
    t = i / 255
    grad.putpixel((0, i), tuple(int(TELA[0][j] * (1 - t) + TELA[1][j] * t) for j in range(3)) + (255,))
grad = grad.resize((x1 - x0, y1 - y0))
recorte = Image.new('L', grad.size, 0)
ImageDraw.Draw(recorte).rounded_rectangle((0, 0, *grad.size), radius=10 * K, fill=255)
mon.paste(grad, (x0, y0), recorte)
cx = (SX0 + SX1) / 2
base = SY1 + QUEIXO
d.polygon(s(cx - 42, base - 4, cx + 42, base - 4, cx + 58, base + 70, cx - 58, base + 70), fill=MARINHO)
d.rounded_rectangle(s(cx - 140, base + 64, cx + 140, base + 94), radius=15 * K, fill=MARINHO)
mon.alpha_composite(aguia.resize((W, H), Image.LANCZOS))
mon = mon.resize((aguia.width, aguia.height), Image.LANCZOS)
mon = mon.crop(mon.getbbox())

def quadrado(img, lado, folga=1.1):
    q = int(max(img.size) * folga)
    c = Image.new('RGBA', (q, q))
    c.paste(img, ((q - img.width) // 2, (q - img.height) // 2), img)
    return c.resize((lado, lado), Image.LANCZOS)

icone = quadrado(mon, 512)
icone.save(ARTE / 'icone.png')

# --- HIPERION original, com os dois fios, sem o acento de CONTABIL logo abaixo ---
wm = np.zeros(ink.shape + (4,), np.uint8)
wm[..., :3] = np.clip(255 - (255 - rgb) / np.where(alpha > 0, alpha, 1)[..., None], 0, 255)
wm[..., 3] = (alpha * 255).astype(np.uint8)
wm = Image.fromarray(wm, 'RGBA').crop((290, 820, 1770, 1087))
wm = wm.crop(wm.getbbox())
wm.save(ARTE / 'hiperion-wordmark.png')
branco = np.asarray(wm).copy()
branco[..., :3] = (244, 247, 251)
wm_branco = Image.fromarray(branco, 'RGBA')
wm_branco.save(ARTE / 'hiperion-wordmark-branco.png')

# --- HIPERION + REMOTEWORK embaixo, no lugar do "ASSESSORIA CONTABIL" do original ---
# Baskerville (vem com o Office) e a fonte instalada mais parecida com o subtitulo original
FONTE_SUB = 'C:/Windows/Fonts/BASKVILL.TTF'
AZUL_SUB = (34, 128, 190)          # amostrado do "ASSESSORIA CONTABIL"
AZUL_SUB_ESCURO = (127, 179, 227)  # o mesmo, clareado para fundo escuro

def subtitulo(cor):
    fonte = ImageFont.truetype(FONTE_SUB, 112)
    texto, espaco = 'REMOTEWORK', 30
    medir = ImageDraw.Draw(Image.new('L', (1, 1)))
    larguras = [medir.textlength(ch, font=fonte) for ch in texto]
    c = Image.new('RGBA', (int(sum(larguras) + espaco * (len(texto) - 1)) + 20, 170))
    d = ImageDraw.Draw(c)
    x = 10
    for ch, l in zip(texto, larguras):
        d.text((x, 10), ch, font=fonte, fill=cor)
        x += l + espaco
    return c.crop(c.getbbox())

def assinatura(marca, cor_sub):
    sub = subtitulo(cor_sub)
    gap = 34
    c = Image.new('RGBA', (marca.width, marca.height + gap + sub.height))
    c.paste(marca, (0, 0), marca)
    c.paste(sub, ((marca.width - sub.width) // 2, marca.height + gap), sub)
    return c

ass = assinatura(wm, AZUL_SUB)
ass_branco = assinatura(wm_branco, AZUL_SUB_ESCURO)
ass.save(ARTE / 'hiperion-remotework.png')
ass_branco.save(ARTE / 'hiperion-remotework-branco.png')

def logo(texto, nome):
    Wl, Hl = 300 * 4, 60 * 4
    c = Image.new('RGBA', (Wl, Hl))
    eh = Hl - 16
    i = mon.resize((round(mon.width * eh / mon.height), eh), Image.LANCZOS)
    c.paste(i, (8, 8), i)
    x0 = 8 + i.width + 40
    tw = Wl - x0 - 8
    th = round(texto.height * tw / texto.width)
    if th > Hl - 24:
        th = Hl - 24
        tw = round(texto.width * th / texto.height)
    t = texto.resize((tw, th), Image.LANCZOS)
    c.paste(t, (x0, (Hl - th) // 2), t)
    c.resize((300, 60), Image.LANCZOS).save(ARTE / nome)

logo(ass, 'logo.png')
logo(ass_branco, 'logo_dark.png')

# --- previa ---
p = Image.new('RGB', (1000, 560), (255, 255, 255))
ImageDraw.Draw(p).rectangle((500, 0, 1000, 560), fill=(22, 33, 59))
for bx in (0, 500):
    g = icone.resize((240, 240), Image.LANCZOS)
    p.paste(g, (bx + 20, 20), g)
    x = bx + 280
    for sz in (96, 48, 32, 16):
        r = icone.resize((sz, sz), Image.LANCZOS)
        p.paste(r, (x, 160 - sz // 2), r)
        x += sz + 12
for nome, bx in (('logo.png', 25), ('logo_dark.png', 525)):
    l = Image.open(ARTE / nome)
    g = l.resize((450, 90), Image.LANCZOS)
    p.paste(g, (bx, 330), g)
    p.paste(l, (bx, 460), l)
p.save(ARTE / 'previa.png')
print('artes geradas em', ARTE)
