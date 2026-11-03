# Hiperion RemoteWork

App de acesso remoto para o home office da Hiperion Assessoria Contábil: o funcionário acessa de casa o PC dele na empresa. Uso interno, sem venda ou distribuição externa.

## Origem

Este projeto é uma versão modificada do [RustDesk](https://github.com/rustdesk/rustdesk) 1.5.1, com a biblioteca [hbb_common](https://github.com/rustdesk/hbb_common) incluída como pasta. Os commits exatos de partida estão em [HIPERION-BASE.txt](HIPERION-BASE.txt).

O RustDesk é da Purslane Tech Pte. Ltd. e tem licença AGPL-3.0. Este projeto segue a mesma licença: veja [LICENCE](LICENCE). Hiperion RemoteWork não é um produto oficial do RustDesk nem tem vínculo com seus autores.

## Modificações em relação ao RustDesk

Alterações feitas em 30/10/2026:

- **Nome e marca:** app renomeado para `HiperionRemoteWork`, com nome, ícones, logos e propriedades do `.exe` trocados, inclusive no instalador.
- **Tela inicial:** texto "Desenvolvido por RustDesk" removido. O copyright original continua em Configurações → Sobre.
- **Barra de abas:** título fixo trocado pelo nome do app.
- **Contas:** login, aba Conta e catálogo de endereços desativados.
- **Links e termos:** links de privacidade, site, preços e acordo de licença do RustDesk removidos da interface. A instalação mostra um aviso da Hiperion. O Sobre mostra a autoria de Guilherme Trevisan e mantém o crédito e o copyright do RustDesk.
- **Instalação:** o instalador agora renomeia o `.exe` para o nome do app, como a rotina de atualização já fazia.
- **Compilação:** workflows reduzidos a Windows x64, com o workflow manual `hiperion-windows.yml`.
- **Repositório:** `libs/hbb_common` entra como pasta, não como submódulo, e o `.gitignore` não ignora mais PNG e SVG.

O servidor ainda é o público do RustDesk, só para teste. Ele será trocado pelo servidor próprio da Hiperion.

## Estrutura

| Pasta | O que tem |
|---|---|
| raiz (`src/`, `flutter/`, `libs/`...) | Código do app, baseado no RustDesk |
| [`kit/`](kit/LEIAME.md) | Scripts para instalar nos PCs da empresa e de casa, o agente de atividade e a marca |
| [`servidor/`](servidor/LEIAME.md) | Servidor próprio em Windows e o painel de atividade |
| [`servidor/monitor/`](servidor/monitor) | Painel: login, perfis, almoço, justificativas, fotos e relatório mensal |

O app, o kit e o painel rodam separados. Só o app passa pela compilação do GitHub Actions.

## Testes do painel

Precisa do Node.js 24.

```bash
cd servidor/monitor
npm test
```

## Compilar

Em **Actions**, abra **Hiperion RemoteWork - Windows** e clique em **Run workflow**. O instalador fica em **Releases → hiperion** e no artefato `hiperion-instalador`.

## Código-fonte

Quem usa o app tem direito a receber este código-fonte, se pedir.
