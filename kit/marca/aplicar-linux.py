# Troca o nome "rustdesk" do pacote .deb pelo nome do app, antes do build do Linux na CI.
# O codigo Linux chama o servico, o binario e o atalho pelo nome do app em minusculas
# (systemctl enable hiperionremotework, grep 'hiperionremotework --server'...), entao o pacote
# precisa usar esse nome tambem. Nada disso fica no repositorio: a CI descarta no fim.
# Uso: python3 aplicar-linux.py <pasta do repositorio> [suporte]
import base64
import re
import sys
from pathlib import Path

SUPORTE = sys.argv[2:] == ['suporte']
NOME = 'hiperionsuporte' if SUPORTE else 'hiperionremotework'
TITULO = 'Hiperion Suporte' if SUPORTE else 'Hiperion RemoteWork'
ICONE = 'arte/icone-suporte.png' if SUPORTE else 'arte/icone.png'

repo = Path(sys.argv[1])
falhas = []


def trocar(relativo, antigo, novo, minimo=1):
    caminho = repo / relativo
    texto = caminho.read_text(encoding='utf-8')
    n = texto.count(antigo)
    if n < minimo:
        falhas.append(f'{relativo}: nao achei {antigo!r}')
        return
    caminho.write_text(texto.replace(antigo, novo), encoding='utf-8')


def trocar_regex(relativo, padrao, novo, minimo=1):
    caminho = repo / relativo
    texto = caminho.read_text(encoding='utf-8')
    texto, n = re.subn(padrao, novo, texto)
    if n < minimo:
        falhas.append(f'{relativo}: nao achei {padrao!r}')
        return
    caminho.write_text(texto, encoding='utf-8')


# nome do executavel do Flutter e o icone da janela
trocar('flutter/linux/CMakeLists.txt', 'set(BINARY_NAME "rustdesk")', f'set(BINARY_NAME "{NOME}")')
trocar('flutter/linux/my_application.cc', 'gtk_icon_theme_load_icon(theme, "rustdesk"',
       f'gtk_icon_theme_load_icon(theme, "{NOME}"')
trocar('flutter/linux/my_application.cc', '_set_title(header_bar, "rustdesk")', f'_set_title(header_bar, "{TITULO}")')
trocar('flutter/linux/my_application.cc', '_set_title(window, "rustdesk")', f'_set_title(window, "{TITULO}")')

# o GNOME prefere o icone .svg ao .png, e o scalable.svg do repositorio e o do RustDesk
icone = base64.b64encode((Path(__file__).parent / ICONE).read_bytes()).decode('ascii')
(repo / 'res/scalable.svg').write_text(
    '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
    'width="512" height="512" viewBox="0 0 512 512">'
    f'<image width="512" height="512" xlink:href="data:image/png;base64,{icone}"/></svg>\n', encoding='utf-8')

# servico systemd, atalhos e scripts do pacote: o nome em minusculas vira o do app
for arquivo in ['res/rustdesk.service', 'res/rustdesk.desktop', 'res/rustdesk-link.desktop',
                'res/DEBIAN/preinst', 'res/DEBIAN/postinst', 'res/DEBIAN/prerm', 'res/DEBIAN/postrm']:
    trocar_regex(arquivo, r'\brustdesk\b', NOME)
# o repositorio guarda esses scripts sem o bit de execucao, e o dpkg-deb recusa assim
for arquivo in ['preinst', 'postinst', 'prerm', 'postrm']:
    (repo / 'res/DEBIAN' / arquivo).chmod(0o755)
trocar('res/rustdesk.service', 'Description=RustDesk', f'Description={TITULO}')
trocar('res/rustdesk.desktop', 'Name=RustDesk', f'Name={TITULO}')
trocar('res/rustdesk-link.desktop', 'Name=RustDesk', f'Name={TITULO}')

# so o empacotamento do .deb do Flutter; librustdesk.so continua com o nome original
build = repo / 'build.py'
texto = build.read_text(encoding='utf-8')
inicio = texto.find('def build_flutter_deb(')
fim = texto.find('\ndef ', inicio + 1)
controle_ini = texto.find('def generate_control_file(')
controle_fim = texto.find('\ndef ', controle_ini + 1)
if min(inicio, fim, controle_ini, controle_fim) < 0:
    sys.exit('Nao achei build_flutter_deb/generate_control_file no build.py: o RustDesk mudou.')

deb = texto[inicio:fim]
for antigo, novo in [
    ('rustdesk.service tmpdeb/usr/share/rustdesk/files/systemd/\')',
     f'rustdesk.service tmpdeb/usr/share/{NOME}/files/systemd/{NOME}.service\')'),
    ('usr/share/rustdesk', f'usr/share/{NOME}'),
    ('usr/bin/rustdesk', f'usr/bin/{NOME}'),
    ('apps/rustdesk.png', f'apps/{NOME}.png'),
    ('apps/rustdesk.svg', f'apps/{NOME}.svg'),
    ('applications/rustdesk.desktop', f'applications/{NOME}.desktop'),
    ('applications/rustdesk-link.desktop', f'applications/{NOME}-link.desktop'),
]:
    if antigo not in deb:
        falhas.append(f'build.py (build_flutter_deb): nao achei {antigo!r}')
    deb = deb.replace(antigo, novo)

controle = texto[controle_ini:controle_fim]
for antigo, novo in [
    ('Package: rustdesk', f'Package: {NOME}'),
    ('Maintainer: rustdesk <info@rustdesk.com>', 'Maintainer: Hiperion Assessoria Contabil'),
    ('Homepage: https://rustdesk.com\n', ''),
    # o Flutter abre a janela pelo EGL; sem ele o app fecha ao abrir (container ou instalacao minima)
    ('Depends: libgtk-3-0t64 | libgtk-3-0,', 'Depends: libegl1, libgtk-3-0t64 | libgtk-3-0,'),
    ('Description: A remote control software.', f'Description: {TITULO}, acesso remoto da Hiperion (baseado no RustDesk).'),
]:
    if antigo not in controle:
        falhas.append(f'build.py (generate_control_file): nao achei {antigo!r}')
    controle = controle.replace(antigo, novo)

partes = sorted([(inicio, fim, deb), (controle_ini, controle_fim, controle)], reverse=True)
for a, b, novo in partes:
    texto = texto[:a] + novo + texto[b:]
build.write_text(texto, encoding='utf-8')

if falhas:
    sys.exit('aplicar-linux.py: o RustDesk mudou, revise:\n  ' + '\n  '.join(falhas))
print('Nomes do pacote Linux trocados para', NOME)
