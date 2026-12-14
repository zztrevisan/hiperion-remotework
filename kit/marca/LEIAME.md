# App com a marca Hiperion (baseado no RustDesk)

O código fica no repositório **privado** `zztrevisan/hiperion-remotework`, para uso interno da Hiperion.

O RustDesk tem licença **AGPL-3.0**. Ela não obriga a deixar o código aberto para o público, mas:
- quem usa o app tem direito a receber o código-fonte, se pedir;
- o arquivo `LICENCE` original precisa ser mantido;
- o nome e a logo "RustDesk" **não podem** ser usados. Por isso trocamos tudo.

Quem compila é o **GitHub Actions**, então você não precisa instalar Rust, Flutter e vcpkg na sua máquina. Em repositório privado a compilação consome os minutos do plano do GitHub (o Windows conta em dobro), por isso o `enxugar-workflow.py` deixou só a versão Windows x64. O Linux tem um workflow à parte, o `hiperion-linux.yml`.

## Como o repositório foi montado

- `libs/hbb_common` entra como pasta normal, não como submódulo: o Actions não consegue baixar um submódulo privado.
- O `.gitignore` original ignora PNG e SVG. O `aplicar-marca.ps1` tira essas regras, senão as imagens ficam fora do repositório e a compilação quebra.
- `HIPERION-BASE.txt` registra de quais commits do RustDesk e do hbb_common o código partiu.
- As compilações ficam em `.github/workflows/` e são disparadas à mão:

| Workflow | Gera |
|---|---|
| `hiperion-windows.yml` | RemoteWork para Windows (`.exe`) |
| `hiperion-linux.yml` | RemoteWork para Linux (`.deb`) |
| `hiperion-suporte-windows.yml` | Suporte para Windows (`.exe`) |
| `hiperion-suporte-linux.yml` | Suporte para Linux (`.AppImage`) |

## Compilar de novo

Em **Actions**, abra **Hiperion RemoteWork - Windows** e clique em **Run workflow**. Ou:

```bash
gh workflow run hiperion-windows.yml --repo zztrevisan/hiperion-remotework --ref main -f versao_hiperion=7
```

Ao terminar, o instalador fica em **Releases → hiperion** e no artefato `hiperion-instalador` da execução. O arquivo se chama `HiperionRemoteWork-1.5.1-h<n>-x86_64.exe` (o `1.5.1` é a versão do RustDesk; o `h<n>` é a numeração da Hiperion, definida no campo **Numero da build Hiperion** do Run workflow) e, ao instalar, vira `HiperionRemoteWork.exe`, em `C:\Program Files\HiperionRemoteWork`.

## Trocar para o nosso servidor

Hoje o `kit/config.ps1` está com `$ServidorHost = 'PUBLICO'`, que usa os servidores públicos do RustDesk: serve só para teste.

1. Suba o servidor (`servidor/LEIAME.md`) e preencha `$ServidorHost` e `$ChaveServidor` no `kit/config.ps1`.
2. Na raiz do repositório, aplique:
   ```powershell
   .\kit\marca\aplicar-marca.ps1 -Repo .
   ```
3. Faça commit, push e compile de novo. Depois, libere a versão em **Atualizações**, no app.

## Artes

O `aplicar-marca.ps1` usa a pasta `kit/marca/arte/`, gerada pelo `kit/marca/gerar-artes.py` a partir do logo oficial (`logo-original.jpg`). O "HIPERION" é sempre o recorte do logo original, nunca uma fonte parecida:
- `icone.png`: a águia branca na tela azul de um monitor, 512×512. Vira o ícone do .exe, da bandeja e do app.
- `logo.png` e `logo_dark.png`: ícone + HIPERION com REMOTEWORK embaixo, 300×60, para a tela inicial nos temas claro e escuro.
- `hiperion-remotework.png` e `-branco.png`: a assinatura sozinha, sem o ícone.

Para usar outras imagens, passe `-Icone`, `-Logo` e `-LogoEscuro`.

## Atualizar quando sair versão nova do RustDesk

Não existe o botão **Sync fork**, porque o repositório não é um fork. Baixe a versão nova do RustDesk e do hbb_common, repita a montagem (hbb_common como pasta, `aplicar-marca.ps1` e `enxugar-workflow.py`) e faça commit no repositório privado. Os dois scripts avisam se algum trecho do código mudou de lugar.

## Pontos de atenção

- **Antivírus e SmartScreen:** um .exe sem assinatura digital gera aviso de "editor desconhecido". Para 30 PCs dá para conviver: é só clicar em "Mais informações → Executar assim mesmo". Para remover o aviso, é preciso comprar um certificado de assinatura de código.
- **Atualização:** com o nome trocado, o app não oferece atualizar para o RustDesk oficial. As atualizações saem só deste repositório.
