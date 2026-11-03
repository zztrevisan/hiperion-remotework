# Deixa no repositorio privado so a compilacao do Windows x64, para economizar minutos do Actions.
# Uso: python enxugar-workflow.py <pasta do repositorio>
import re
import sys
from pathlib import Path

repo = Path(sys.argv[1])
pasta = repo / '.github' / 'workflows'
MANTER = {'flutter-build.yml', 'bridge.yml', 'third-party-RustDeskTempTopMostWindow.yml'}
JOBS = {'generate-bridge', 'build-RustDeskTempTopMostWindow', 'build-for-windows-flutter'}

for arquivo in pasta.iterdir():
    if arquivo.name not in MANTER:
        arquivo.unlink()

alvo = pasta / 'flutter-build.yml'
texto = alvo.read_text(encoding='utf-8')
inicio = texto.index('\njobs:\n') + len('\njobs:\n')
cabecalho, corpo = texto[:inicio], texto[inicio:]

# corta o arquivo em blocos, um por job (linhas com 2 espacos terminando em ':')
partes = re.split(r'(?m)^(?=  [A-Za-z][\w-]*:\s*$)', corpo)
blocos = [p for p in partes if p.split(':', 1)[0].strip() in JOBS]
if len(blocos) != len(JOBS):
    sys.exit('Nao achei todos os jobs do Windows: o workflow do RustDesk mudou.')
corpo = ''.join(blocos)

corpo = corpo.replace('    needs: [validate-update-metadata-keys]\n', '')
# tira as entradas de ARM64 das matrizes
corpo, n1 = re.subn(r' +- \{\n +target: windows-11-arm,.*?\n +\}\n', '', corpo, count=1, flags=re.S)
corpo, n2 = re.subn(r' +- \{\n +target: aarch64-pc-windows-msvc,.*?\n +\}\n', '', corpo, count=1, flags=re.S)
if not (n1 and n2):
    sys.exit('Nao achei as entradas ARM64: o workflow do RustDesk mudou.')

# guarda o instalador como artefato logo que ele fica pronto, antes do passo do MSI
passo = """      - name: Upload instalador Hiperion
        if: env.UPLOAD_ARTIFACT == 'true'
        uses: actions/upload-artifact@043fb46d1a93c77aae656e7c1c64a875d1fc6a0a # v7.0.1
        with:
          name: hiperion-instalador
          path: ./SignOutput/rustdesk-*.exe
          if-no-files-found: error

"""
marca = '      - name: Add MSBuild to PATH\n'
if corpo.count(marca) != 1:
    sys.exit('Nao achei onde guardar o instalador: o workflow do RustDesk mudou.')
corpo = corpo.replace(marca, passo + marca)
alvo.write_text(cabecalho + corpo, encoding='utf-8')

(pasta / 'hiperion-windows.yml').write_text("""name: Hiperion RemoteWork - Windows

on:
  workflow_dispatch:

permissions:
  contents: write

jobs:
  windows:
    uses: ./.github/workflows/flutter-build.yml
    secrets: inherit
    with:
      upload-artifact: true
      upload-tag: "hiperion"
""", encoding='utf-8')
print('workflows:', sorted(a.name for a in pasta.iterdir()))
