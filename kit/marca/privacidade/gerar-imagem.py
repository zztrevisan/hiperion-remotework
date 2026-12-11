# Gera a imagem da tela de privacidade (1920x1080) que aparece no monitor do PC acessado.
# O nome do funcionario e o do PC nao entram aqui: a WindowInjection.dll escreve na hora
# no espaco vazio do meio (ver aplicar.py). Uso: python gerar-imagem.py   (precisa de Pillow)
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ARTE = Path(__file__).parent.parent / 'arte'
SAIDA = Path(__file__).parent / 'privacidade.png'
FUNDO = (22, 30, 52)        # azul-marinho da marca, escurecido; a dll pinta as bordas com a mesma cor
SUAVE = (156, 195, 230)
APAGADO = (120, 138, 170)
FONTE = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'

img = Image.new('RGB', (1920, 1080), FUNDO)
icone = Image.open(ARTE / 'icone.png').convert('RGBA')
marca = Image.open(ARTE / 'hiperion-remotework-branco.png').convert('RGBA')
altura = 170
icone = icone.resize((altura, altura), Image.LANCZOS)
marca = marca.resize((round(marca.width * altura * 0.82 / marca.height), round(altura * 0.82)), Image.LANCZOS)
largura = icone.width + 36 + marca.width
x = (1920 - largura) // 2
y = 250
img.paste(icone, (x, y), icone)
img.paste(marca, (x + icone.width + 36, y + (altura - marca.height) // 2), marca)

d = ImageDraw.Draw(img)
def centro(texto, topo, tamanho, cor):
    fonte = ImageFont.truetype(FONTE, tamanho)
    larg = d.textlength(texto, font=fonte)
    d.text(((1920 - larg) / 2, topo), texto, font=fonte, fill=cor)

centro('Este computador está sendo usado remotamente', 880, 34, SUAVE)
centro('Pressione Ctrl + P para sair', 932, 26, APAGADO)
img.save(SAIDA, optimize=True)
print(SAIDA, SAIDA.stat().st_size, 'bytes')
